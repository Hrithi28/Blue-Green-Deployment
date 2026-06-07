from flask import Flask, jsonify, render_template_string
import os
import socket

app = Flask(__name__)

VERSION = os.environ.get("APP_VERSION", "v1")
ENV_COLOR = os.environ.get("ENV_COLOR", "blue")
HOSTNAME = socket.gethostname()

HTML_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Blue-Green Demo App - {{ version }}</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', sans-serif;
            background: {{ '#0d47a1' if color == 'blue' else '#1b5e20' }};
            color: white;
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .card {
            background: rgba(255,255,255,0.1);
            border-radius: 16px;
            padding: 48px;
            text-align: center;
            backdrop-filter: blur(10px);
            border: 1px solid rgba(255,255,255,0.2);
            max-width: 480px;
            width: 90%;
        }
        .badge {
            display: inline-block;
            background: {{ '#1565c0' if color == 'blue' else '#2e7d32' }};
            border: 2px solid rgba(255,255,255,0.4);
            border-radius: 99px;
            padding: 6px 24px;
            font-size: 13px;
            letter-spacing: 2px;
            text-transform: uppercase;
            margin-bottom: 24px;
        }
        h1 { font-size: 48px; font-weight: 700; margin-bottom: 8px; }
        .version { font-size: 22px; opacity: 0.8; margin-bottom: 32px; }
        .info { background: rgba(0,0,0,0.2); border-radius: 8px; padding: 16px; text-align: left; font-size: 14px; line-height: 2; }
        .info span { opacity: 0.6; }
    </style>
</head>
<body>
    <div class="card">
        <div class="badge">{{ color }} environment</div>
        <h1>{{ version }}</h1>
        <p class="version">Blue-Green Deployment Demo</p>
        <div class="info">
            <div><span>Pod Hostname:</span> {{ hostname }}</div>
            <div><span>Environment:</span> {{ color }}</div>
            <div><span>Version:</span> {{ version }}</div>
        </div>
    </div>
</body>
</html>
"""

@app.route("/")
def index():
    return render_template_string(
        HTML_TEMPLATE,
        version=VERSION,
        color=ENV_COLOR,
        hostname=HOSTNAME
    )

@app.route("/health")
def health():
    return jsonify({"status": "healthy", "version": VERSION, "env": ENV_COLOR}), 200

@app.route("/info")
def info():
    return jsonify({
        "version": VERSION,
        "environment": ENV_COLOR,
        "hostname": HOSTNAME
    })

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
