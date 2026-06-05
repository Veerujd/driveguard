import os
from flask import Flask, request, jsonify
import pymysql
from werkzeug.security import generate_password_hash, check_password_hash

app = Flask(__name__)

# Fetch MySQL credentials from environment variables (useful for Render deployment)
# If not found, fallback to localhost for local testing
DB_HOST = os.getenv('DB_HOST', 'mysql-2f6c0ce9-veerugouda2002-69a6.l.aivencloud.com')
DB_USER = os.getenv('DB_USER', 'avnadmin')
DB_PASS = os.getenv('DB_PASS', 'AVNS_7OZfWGFLhLQCouPUH8x')
DB_NAME = os.getenv('DB_NAME', 'defaultdb')
DB_PORT = int(os.getenv('DB_PORT', 16142))

def get_db_connection():
    # Aiven requires SSL. Check if ca.pem exists in the backend folder.
    ssl_args = {}
    if os.path.exists('ca.pem'):
        ssl_args = {'ssl': {'ca': 'ca.pem'}}

    return pymysql.connect(
        host=DB_HOST,
        user=DB_USER,
        password=DB_PASS,
        database=DB_NAME,
        port=DB_PORT,
        cursorclass=pymysql.cursors.DictCursor,
        **ssl_args
    )

def init_db():
    try:
        # First, connect without a specific database to ensure it exists
        ssl_args = {}
        if os.path.exists('ca.pem'):
            ssl_args = {'ssl': {'ca': 'ca.pem'}}

        temp_conn = pymysql.connect(
            host=DB_HOST,
            user=DB_USER,
            password=DB_PASS,
            port=DB_PORT,
            **ssl_args
        )
        with temp_conn.cursor() as cursor:
            cursor.execute(f"CREATE DATABASE IF NOT EXISTS {DB_NAME}")
        temp_conn.commit()
        temp_conn.close()

        # Now connect to the newly created database
        conn = get_db_connection()
        with conn.cursor() as cursor:
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS users (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    name VARCHAR(100) NOT NULL,
                    mobile VARCHAR(20) NOT NULL UNIQUE,
                    email VARCHAR(150) NOT NULL,
                    dob VARCHAR(20) NOT NULL,
                    city VARCHAR(100) NOT NULL,
                    password_hash VARCHAR(255) NOT NULL,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                )
            ''')
        conn.commit()
        conn.close()
    except Exception as e:
        print(f"Error initializing DB: {e}")

@app.route('/api/register', methods=['POST'])
def register():
    data = request.json
    required_fields = ['name', 'mobile', 'email', 'dob', 'city', 'password']
    if not all(field in data for field in required_fields):
        return jsonify({'error': 'Missing required fields'}), 400

    name = data['name']
    mobile = data['mobile']
    email = data['email']
    dob = data['dob']
    city = data['city']
    password = data['password']

    hashed_password = generate_password_hash(password)

    try:
        conn = get_db_connection()
        with conn.cursor() as cursor:
            # Check if user already exists
            cursor.execute("SELECT id FROM users WHERE mobile = %s OR email = %s", (mobile, email))
            if cursor.fetchone():
                return jsonify({'error': 'User with this mobile or email already exists'}), 409

            # Insert new user
            cursor.execute('''
                INSERT INTO users (name, mobile, email, dob, city, password_hash)
                VALUES (%s, %s, %s, %s, %s, %s)
            ''', (name, mobile, email, dob, city, hashed_password))
        
        conn.commit()
        conn.close()
        return jsonify({'message': 'User registered successfully', 'status': 'success'}), 201
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/login', methods=['POST'])
def login():
    data = request.json
    if 'mobile_or_email' not in data or 'password' not in data:
        return jsonify({'error': 'Missing mobile/email or password'}), 400

    identifier = data['mobile_or_email']
    password = data['password']

    try:
        conn = get_db_connection()
        with conn.cursor() as cursor:
            cursor.execute("SELECT * FROM users WHERE mobile = %s OR email = %s", (identifier, identifier))
            user = cursor.fetchone()
        conn.close()

        if user and check_password_hash(user['password_hash'], password):
            return jsonify({
                'message': 'Login successful',
                'status': 'success',
                'user': {
                    'id': user['id'],
                    'name': user['name'],
                    'mobile': user['mobile'],
                    'email': user['email'],
                    'dob': user['dob'],
                    'city': user['city']
                }
            }), 200
        else:
            return jsonify({'error': 'Invalid credentials'}), 401
    except Exception as e:
        return jsonify({'error': str(e)}), 500

if __name__ == '__main__':
    # Initialize DB table if it doesn't exist (assuming DB exists)
    init_db()
    app.run(host='0.0.0.0', port=5000, debug=True)
