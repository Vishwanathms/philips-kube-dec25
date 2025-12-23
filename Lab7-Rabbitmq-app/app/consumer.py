import pika
import json
import psycopg2
import os
import time
from datetime import datetime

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
    conn = psycopg2.connect(
        host=DB_HOST,
        port=DB_PORT,
        database=DB_NAME,
        user=DB_USER,
        password=DB_PASS
    )
    return conn

def process_task(task_data):
    """Process the task - simulate CPU intensive work"""
    print(f"Processing task: {task_data.get('task_id')}")
    
    # Simulate work - CPU intensive calculation
    result = 0
    for i in range(100000):
        result += i ** 2
    
    # Update database
    conn = get_db_connection()
    cursor = conn.cursor()
    
    cursor.execute(
        "UPDATE tasks SET status = %s, processed_at = %s WHERE task_id = %s",
        ('processed', datetime.now(), task_data.get('task_id'))
    )
    
    conn.commit()
    cursor.close()
    conn.close()
    
    print(f"Task {task_data.get('task_id')} processed successfully")

def callback(ch, method, properties, body):
    """Callback function for message processing"""
    try:
        task_data = json.loads(body)
        print(f"Received task: {task_data}")
        
        process_task(task_data)
        
        # Acknowledge message
        ch.basic_ack(delivery_tag=method.delivery_tag)
    except Exception as e:
        print(f"Error processing message: {e}")
        # Reject and requeue the message
        ch.basic_nack(delivery_tag=method.delivery_tag, requeue=True)

def main():
    """Main consumer loop"""
    print("Starting RabbitMQ consumer...")
    
    # Wait for RabbitMQ to be ready
    max_retries = 30
    retry_count = 0
    
    while retry_count < max_retries:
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
            break
        except Exception as e:
            retry_count += 1
            print(f"Failed to connect to RabbitMQ (attempt {retry_count}/{max_retries}): {e}")
            time.sleep(5)
    
    if retry_count >= max_retries:
        print("Failed to connect to RabbitMQ after maximum retries")
        return
    
    channel = connection.channel()
    channel.queue_declare(queue=RABBITMQ_QUEUE, durable=True)
    
    # Set QoS to process one message at a time
    channel.basic_qos(prefetch_count=1)
    
    channel.basic_consume(
        queue=RABBITMQ_QUEUE,
        on_message_callback=callback
    )
    
    print(f"Waiting for messages in queue: {RABBITMQ_QUEUE}")
    print("To exit press CTRL+C")
    
    try:
        channel.start_consuming()
    except KeyboardInterrupt:
        print("Shutting down consumer...")
        channel.stop_consuming()
    
    connection.close()

if __name__ == '__main__':
    main()
