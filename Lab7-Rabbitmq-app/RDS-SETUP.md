# Database Setup for RDS

## Create RDS Instance via AWS Console

1. Go to AWS RDS Console
2. Click "Create database"
3. Configuration:
   - **Engine**: PostgreSQL 15.x
   - **Template**: Free tier (for testing) or Dev/Test
   - **DB instance identifier**: `python-app-db`
   - **Master username**: `postgres`
   - **Master password**: Choose a strong password
   - **DB instance class**: db.t3.micro (or larger)
   - **Storage**: 20 GB gp2
   - **VPC**: Same VPC as your EKS cluster
   - **Public access**: No
   - **VPC security group**: Create new or use existing
   - **Database name**: `appdb`

4. **Important**: Configure security group to allow PostgreSQL (port 5432) from EKS nodes

## Create RDS Instance via CLI

```bash
# Set variables
DB_NAME="appdb"
DB_USERNAME="postgres"
DB_PASSWORD="ChangeMe123!"  # Use a strong password
VPC_SECURITY_GROUP_ID="sg-xxxxx"  # Your EKS security group

# Create RDS instance
aws rds create-db-instance \
    --db-instance-identifier python-app-db \
    --db-instance-class db.t3.micro \
    --engine postgres \
    --engine-version 15.4 \
    --master-username $DB_USERNAME \
    --master-user-password $DB_PASSWORD \
    --allocated-storage 20 \
    --storage-type gp2 \
    --vpc-security-group-ids $VPC_SECURITY_GROUP_ID \
    --db-name $DB_NAME \
    --no-publicly-accessible \
    --backup-retention-period 7 \
    --preferred-backup-window "03:00-04:00" \
    --preferred-maintenance-window "mon:04:00-mon:05:00" \
    --tags Key=Environment,Value=Lab Key=Application,Value=PythonRabbitMQ

# Wait for instance to be available (takes ~5-10 minutes)
aws rds wait db-instance-available --db-instance-identifier python-app-db

# Get RDS endpoint
RDS_ENDPOINT=$(aws rds describe-db-instances \
    --db-instance-identifier python-app-db \
    --query 'DBInstances[0].Endpoint.Address' \
    --output text)

echo "RDS Endpoint: $RDS_ENDPOINT"
```

## Configure Security Group

```bash
# Get EKS cluster security group
EKS_CLUSTER_NAME="your-cluster-name"
EKS_SG=$(aws eks describe-cluster \
    --name $EKS_CLUSTER_NAME \
    --query 'cluster.resourcesVpcConfig.clusterSecurityGroupId' \
    --output text)

# Add inbound rule to RDS security group
RDS_SG_ID="sg-xxxxx"  # RDS security group ID

aws ec2 authorize-security-group-ingress \
    --group-id $RDS_SG_ID \
    --protocol tcp \
    --port 5432 \
    --source-group $EKS_SG \
    --group-owner-id $(aws sts get-caller-identity --query Account --output text)
```

## Initialize Database Schema (Automatic)

The application automatically creates the required table on first run:

```sql
CREATE TABLE IF NOT EXISTS tasks (
    id SERIAL PRIMARY KEY,
    task_id VARCHAR(255) UNIQUE,
    message TEXT,
    status VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP
);
```

## Manual Database Access

```bash
# From a pod in the cluster
kubectl run -it --rm postgres-client --image=postgres:15 --restart=Never -- \
  psql -h <rds-endpoint> -U postgres -d appdb

# Or from local machine (if RDS is publicly accessible)
psql -h <rds-endpoint> -U postgres -d appdb
```

## Useful SQL Queries

```sql
-- View all tasks
SELECT * FROM tasks ORDER BY created_at DESC LIMIT 10;

-- Count tasks by status
SELECT status, COUNT(*) FROM tasks GROUP BY status;

-- Clear all tasks
TRUNCATE TABLE tasks;

-- View recent tasks
SELECT task_id, message, status, created_at, processed_at 
FROM tasks 
WHERE created_at > NOW() - INTERVAL '1 hour' 
ORDER BY created_at DESC;
```

## Update Helm Values

After creating RDS, update [app-chart/values.yaml](app-chart/values.yaml):

```yaml
database:
  host: "python-app-db.xxxxx.us-east-1.rds.amazonaws.com"  # Your RDS endpoint
  port: "5432"
  name: "appdb"
  username: "postgres"
  password: "ChangeMe123!"  # Your password
```

## Using AWS Secrets Manager (Recommended for Production)

```bash
# Create secret in Secrets Manager
aws secretsmanager create-secret \
    --name python-app/database \
    --secret-string '{
        "username":"postgres",
        "password":"ChangeMe123!",
        "engine":"postgres",
        "host":"python-app-db.xxxxx.us-east-1.rds.amazonaws.com",
        "port":"5432",
        "dbname":"appdb"
    }'

# Grant EKS service account access to the secret
# (requires IRSA - IAM Roles for Service Accounts)
```

## Monitoring RDS

```bash
# Check RDS metrics
aws cloudwatch get-metric-statistics \
    --namespace AWS/RDS \
    --metric-name DatabaseConnections \
    --dimensions Name=DBInstanceIdentifier,Value=python-app-db \
    --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%S) \
    --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
    --period 300 \
    --statistics Average
```

## Cleanup

```bash
# Delete RDS instance (no final snapshot)
aws rds delete-db-instance \
    --db-instance-identifier python-app-db \
    --skip-final-snapshot

# Delete with final snapshot
aws rds delete-db-instance \
    --db-instance-identifier python-app-db \
    --final-db-snapshot-identifier python-app-db-final-snapshot
```
