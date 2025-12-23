from flask import Flask, request, jsonify
import pika
import psycopg2
import os
import json
import time
from datetime import datetime

app = Flask(__name__)

# RabbitMQ Configuration
RABBITMQ_HOST = os.getenv('RABBITMQ_HOST', 'rabbitmq-service')
RABBITMQ_PORT = int(os.getenv('RABBITMQ_PORT', '5672'))
RABBITMQ_USER = os.getenv('RABBITMQ_USER', 'user')
RABBITMQ_PASS = os.getenv('RABBITMQ_PASS', 'password')
RABBITMQ_QUEUE = os.getenv('RABBITMQ_QUEUE', 'task_queue')

# RDS Configuration
DB_HOST = os.getenv('DB_HOST', 'localhost')
DB_PORT = os.getenv('DB_PORT', '5432')
DB_NAME = os.getenv('DB_NAME', 'appdb')
DB_USER = os.getenv('DB_USER', 'postgres')
DB_PASS = os.getenv('DB_PASS', 'password')

def get_db_connection():
    """Create database connection"""
    try:
        conn = psycopg2.connect(
            host=DB_HOST,
            port=DB_PORT,
            database=DB_NAME,
            user=DB_USER,
            password=DB_PASS
        )
        return conn
    except Exception as e:
        print(f"Database connection error: {e}")
        return None

def get_rabbitmq_connection():
    """Create RabbitMQ connection"""
    try:
        credentials = pika.PlainCredentials(RABBITMQ_USER, RABBITMQ_PASS)
        parameters = pika.ConnectionParameters(
            host=RABBITMQ_HOST,
            port=RABBITMQ_PORT,
            credentials=credentials,
            heartbeat=600,
            blocked_connection_timeout=300
        )
        connection = pika.BlockingConnection(parameters)
        return connection
    except Exception as e:
        print(f"RabbitMQ connection error: {e}")
        return None

def init_db():
    """Initialize database tables"""
    conn = get_db_connection()
    if conn:
        try:
            cursor = conn.cursor()
            cursor.execute("""
                CREATE TABLE IF NOT EXISTS tasks (
                    id SERIAL PRIMARY KEY,
                    task_id VARCHAR(255) UNIQUE,
                    message TEXT,
                    status VARCHAR(50),
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    processed_at TIMESTAMP
                )
            """)
            conn.commit()
            cursor.close()
            conn.close()
            print("Database initialized successfully")
        except Exception as e:
            print(f"Database initialization error: {e}")

@app.route('/health', methods=['GET'])
def health():
    """Health check endpoint"""
    return jsonify({"status": "healthy", "timestamp": datetime.now().isoformat()}), 200

@app.route('/readiness', methods=['GET'])
def readiness():
    """Readiness check - verify DB and RabbitMQ connections"""
    db_healthy = False
    rabbitmq_healthy = False
    
    # Check database
    conn = get_db_connection()
    if conn:
        try:
            cursor = conn.cursor()
            cursor.execute("SELECT 1")
            cursor.close()
            conn.close()
            db_healthy = True
        except:
            pass
    
    # Check RabbitMQ
    rmq_conn = get_rabbitmq_connection()
    if rmq_conn:
        try:
            rmq_conn.close()
            rabbitmq_healthy = True
        except:
            pass
    
    if db_healthy and rabbitmq_healthy:
        return jsonify({
            "status": "ready",
            "database": "connected",
            "rabbitmq": "connected"
        }), 200
    else:
        return jsonify({
            "status": "not ready",
            "database": "connected" if db_healthy else "disconnected",
            "rabbitmq": "connected" if rabbitmq_healthy else "disconnected"
        }), 503

@app.route('/publish', methods=['POST'])
def publish_message():
    """Publish message to RabbitMQ queue"""
    data = request.get_json()
    message = data.get('message', 'Default task')
    task_id = data.get('task_id', f"task_{int(time.time() * 1000)}")
    
    # Save to database
    conn = get_db_connection()
    if conn:
        try:
            cursor = conn.cursor()
            cursor.execute(
                "INSERT INTO tasks (task_id, message, status) VALUES (%s, %s, %s) ON CONFLICT (task_id) DO NOTHING",
                (task_id, message, 'queued')
            )
            conn.commit()
            cursor.close()
            conn.close()
        except Exception as e:
            return jsonify({"error": f"Database error: {str(e)}"}), 500
    
    # Publish to RabbitMQ
    connection = get_rabbitmq_connection()
    if not connection:
        return jsonify({"error": "Failed to connect to RabbitMQ"}), 500
    
    try:
        channel = connection.channel()
        channel.queue_declare(queue=RABBITMQ_QUEUE, durable=True)
        
        message_body = json.dumps({
            'task_id': task_id,
            'message': message,
            'timestamp': datetime.now().isoformat()
        })
        
        channel.basic_publish(
            exchange='',
            routing_key=RABBITMQ_QUEUE,
            body=message_body,
            properties=pika.BasicProperties(
                delivery_mode=2,  # make message persistent
            )
        )
        
        connection.close()
        
        return jsonify({
            "status": "published",
            "task_id": task_id,
            "message": message
        }), 201
    except Exception as e:
        return jsonify({"error": f"RabbitMQ error: {str(e)}"}), 500

@app.route('/tasks', methods=['GET'])
def get_tasks():
    """Get all tasks from database"""
    conn = get_db_connection()
    if not conn:
        return jsonify({"error": "Database connection failed"}), 500
    
    try:
        cursor = conn.cursor()
        cursor.execute("SELECT task_id, message, status, created_at, processed_at FROM tasks ORDER BY created_at DESC LIMIT 100")
        rows = cursor.fetchall()
        
        tasks = []
        for row in rows:
            tasks.append({
                'task_id': row[0],
                'message': row[1],
                'status': row[2],
                'created_at': row[3].isoformat() if row[3] else None,
                'processed_at': row[4].isoformat() if row[4] else None
            })
        
        cursor.close()
        conn.close()
        
        return jsonify({"tasks": tasks, "count": len(tasks)}), 200
    except Exception as e:
        return jsonify({"error": f"Database error: {str(e)}"}), 500

@app.route('/stats', methods=['GET'])
def get_stats():
    """Get task statistics"""
    conn = get_db_connection()
    if not conn:
        return jsonify({"error": "Database connection failed"}), 500
    
    try:
        cursor = conn.cursor()
        cursor.execute("SELECT status, COUNT(*) FROM tasks GROUP BY status")
        rows = cursor.fetchall()
        
        stats = {row[0]: row[1] for row in rows}
        
        cursor.close()
        conn.close()
        
        return jsonify({"stats": stats}), 200
    except Exception as e:
        return jsonify({"error": f"Database error: {str(e)}"}), 500

@app.route('/stress', methods=['GET'])
def stress_test():
    """CPU intensive endpoint for testing autoscaling"""
    iterations = int(request.args.get('iterations', 1000000))
    
    # CPU intensive task
    result = 0
    for i in range(iterations):
        result += i ** 2
    
    return jsonify({
        "message": "Stress test completed",
        "iterations": iterations,
        "result": result
    }), 200

if __name__ == '__main__':
    print("Initializing database...")
    init_db()
    print(f"Starting Flask app on port 5000")
    app.run(host='0.0.0.0', port=5000, debug=False)
