#!/data/data/com.termux/files/usr/bin/bash

# Vibe ai – Termux launcher with tgpt AI engine
# Usage: ./vibe-ai.sh [start|stop|status|restart|help]

set -e

SCRIPT_NAME="Vibe ai"
BASE_DIR="$HOME/.vibe-ai"
mkdir -p "$BASE_DIR"
PID_FILE="$BASE_DIR/vibe-ai.pid"
LOG_FILE="$BASE_DIR/vibe-ai.log"
SERVER_PORT=8080

# ─── helpers ────────────────────────────────────────────────
print_help() {
    cat << EOF
✨ ${SCRIPT_NAME} – your gentle AI companion

Usage:
  $0 start      Start the server (default)
  $0 stop       Stop the server
  $0 status     Check if server is running
  $0 restart    Restart the server
  $0 help       Show this help

The dashboard will be available at:
  http://localhost:${SERVER_PORT}/

To create a quick alias, add this to your ~/.bashrc:
  alias vibe='~/vibe-ai.sh'
EOF
}

is_running() {
    [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

get_pid() {
    cat "$PID_FILE" 2>/dev/null || echo ""
}

# ─── start ──────────────────────────────────────────────────
start_server() {
    if is_running; then
        echo "✅ ${SCRIPT_NAME} is already running (PID: $(get_pid))."
        return 0
    fi

    echo "🚀 Starting ${SCRIPT_NAME} server..."

    # Ensure python is installed
    pkg install -y python 2>/dev/null || true

    # Write the Python server with embedded HTML
    cat > ~/vibe-server.py << 'PYEOF'
import http.server
import json
import subprocess
import urllib.parse
import os
import sys

HTML_PAGE = '''
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Vibe ai · your gentle companion</title>
    <link rel="preconnect" href="https://fonts.googleapis.com" />
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin />
    <link href="https://fonts.googleapis.com/css2?family=Quicksand:wght@300;400;500;600;700&display=swap" rel="stylesheet" />
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.0.0-beta3/css/all.min.css" />
    <style>
        /* ── reset & base ── */
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Quicksand', sans-serif;
            background: radial-gradient(ellipse at 20% 50%, #f9e8ff 0%, #e8d5f5 40%, #d4c4f0 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
            margin: 0;
        }
        .app-container {
            width: 100%;
            max-width: 1100px;
            height: 90vh;
            max-height: 800px;
            background: rgba(255, 255, 255, 0.30);
            backdrop-filter: blur(24px) saturate(180%);
            -webkit-backdrop-filter: blur(24px) saturate(180%);
            border-radius: 48px;
            box-shadow: 0 25px 60px rgba(120, 80, 160, 0.20), inset 0 1px 0 rgba(255, 255, 255, 0.60);
            border: 1px solid rgba(255, 255, 255, 0.40);
            display: flex;
            flex-direction: column;
            overflow: hidden;
            position: relative;
            transition: all 0.3s ease;
        }
        .header {
            padding: 18px 30px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            border-bottom: 1px solid rgba(255, 255, 255, 0.25);
            flex-shrink: 0;
        }
        .logo {
            display: flex;
            align-items: center;
            gap: 12px;
            font-weight: 700;
            font-size: 22px;
            color: #4a2f6b;
            letter-spacing: -0.5px;
        }
        .logo i { font-size: 28px; color: #7c5cbf; filter: drop-shadow(0 2px 8px rgba(124, 92, 191, 0.30)); }
        .logo span {
            background: linear-gradient(135deg, #6b4c9a, #9b7fd4);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;
        }
        .header-actions {
            display: flex;
            align-items: center;
            gap: 10px;
        }
        .header-actions button {
            background: rgba(255, 255, 255, 0.35);
            border: none;
            width: 42px;
            height: 42px;
            border-radius: 50%;
            font-size: 18px;
            color: #4a2f6b;
            cursor: pointer;
            transition: all 0.25s ease;
            backdrop-filter: blur(4px);
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .header-actions button:hover {
            background: rgba(255, 255, 255, 0.60);
            transform: scale(1.05);
            box-shadow: 0 4px 16px rgba(124, 92, 191, 0.20);
        }
        .header-actions .settings-btn.active {
            background: #7c5cbf;
            color: #fff;
        }
        .status-badge {
            font-size: 12px;
            font-weight: 600;
            padding: 6px 16px;
            border-radius: 40px;
            background: rgba(124, 92, 191, 0.15);
            color: #4a2f6b;
            display: flex;
            align-items: center;
            gap: 8px;
            letter-spacing: 0.3px;
            border: 1px solid rgba(124, 92, 191, 0.10);
        }
        .status-badge .dot {
            width: 8px;
            height: 8px;
            border-radius: 50%;
            background: #7c5cbf;
            display: inline-block;
            animation: pulse-dot 1.8s ease-in-out infinite;
        }
        .status-badge .dot.listening { background: #4fc3a1; animation: pulse-dot 0.8s ease-in-out infinite; }
        .status-badge .dot.speaking { background: #ff8a80; animation: pulse-dot 0.5s ease-in-out infinite; }
        .status-badge .dot.thinking { background: #ffd54f; animation: pulse-dot 1.0s ease-in-out infinite; }
        @keyframes pulse-dot {
            0%, 100% { transform: scale(1); opacity: 1; }
            50% { transform: scale(1.6); opacity: 0.6; }
        }
        .main-content {
            flex: 1;
            display: flex;
            flex-direction: column;
            padding: 20px 30px 10px;
            overflow: hidden;
            gap: 16px;
        }
        .avatar-area {
            display: flex;
            justify-content: center;
            align-items: center;
            padding: 10px 0 6px;
            flex-shrink: 0;
            position: relative;
        }
        .avatar-wrapper {
            position: relative;
            width: 140px;
            height: 140px;
        }
        .avatar-wrapper .ring {
            position: absolute;
            border-radius: 50%;
            border: 1.5px solid rgba(124, 92, 191, 0.15);
            top: 50%;
            left: 50%;
            transform: translate(-50%, -50%);
            pointer-events: none;
            animation: ring-float 4s ease-in-out infinite;
        }
        .avatar-wrapper .ring:nth-child(1) { width: 180px; height: 180px; animation-delay: 0s; }
        .avatar-wrapper .ring:nth-child(2) { width: 210px; height: 210px; animation-delay: 1.2s; border-color: rgba(124, 92, 191, 0.08); }
        .avatar-wrapper .ring:nth-child(3) { width: 240px; height: 240px; animation-delay: 2.4s; border-color: rgba(124, 92, 191, 0.05); }
        @keyframes ring-float {
            0%, 100% { transform: translate(-50%, -50%) scale(1) rotate(0deg); opacity: 0.6; }
            50% { transform: translate(-50%, -50%) scale(1.08) rotate(8deg); opacity: 1; }
        }
        .character {
            position: relative;
            width: 140px;
            height: 140px;
            border-radius: 50%;
            background: linear-gradient(145deg, #c9b5e8, #a889d4);
            box-shadow: 0 12px 40px rgba(124, 92, 191, 0.30), inset 0 -4px 12px rgba(0, 0, 0, 0.06);
            display: flex;
            align-items: center;
            justify-content: center;
            transition: all 0.4s ease;
            animation: float 3.6s ease-in-out infinite;
            z-index: 2;
            cursor: pointer;
        }
        .character .face { position: relative; width: 70%; height: 70%; }
        .eyes {
            display: flex;
            justify-content: space-between;
            padding: 0 4px;
            margin-top: 8px;
        }
        .eye {
            width: 26px;
            height: 30px;
            background: rgba(255, 255, 255, 0.85);
            border-radius: 50%;
            position: relative;
            display: flex;
            align-items: center;
            justify-content: center;
            box-shadow: inset 0 2px 6px rgba(0, 0, 0, 0.06);
            transition: all 0.3s ease;
        }
        .eye .pupil {
            width: 12px;
            height: 14px;
            background: radial-gradient(circle at 40% 40%, #3d2a5c, #1f1335);
            border-radius: 50%;
            position: relative;
            transition: all 0.2s ease;
        }
        .eye .pupil::after {
            content: '';
            position: absolute;
            top: 2px;
            right: 2px;
            width: 4px;
            height: 4px;
            background: rgba(255, 255, 255, 0.40);
            border-radius: 50%;
        }
        .mouth {
            margin: 10px auto 0;
            width: 30px;
            height: 14px;
            border-bottom: 4px solid #3d2a5c;
            border-radius: 0 0 20px 20px;
            transition: all 0.3s ease;
            position: relative;
        }
        .mouth.speaking {
            height: 18px;
            border-bottom-width: 6px;
            animation: speak-mouth 0.25s ease-in-out infinite alternate;
        }
        .mouth.happy { height: 18px; border-bottom-width: 5px; }
        .mouth.thinking {
            width: 20px;
            height: 10px;
            border-bottom: 3px dashed #3d2a5c;
            border-radius: 0;
            animation: think-mouth 1.2s ease-in-out infinite;
        }
        @keyframes speak-mouth {
            0% { height: 10px; border-bottom-width: 4px; }
            100% { height: 22px; border-bottom-width: 8px; }
        }
        @keyframes think-mouth {
            0%, 100% { transform: scaleX(1); opacity: 0.4; }
            50% { transform: scaleX(0.6); opacity: 1; }
        }
        .blush {
            position: absolute;
            width: 18px;
            height: 12px;
            background: rgba(255, 150, 180, 0.35);
            border-radius: 50%;
            filter: blur(4px);
            bottom: 20%;
            transition: all 0.5s ease;
        }
        .blush.left { left: -4px; }
        .blush.right { right: -4px; }
        .character:hover .blush { opacity: 0.8; transform: scale(1.2); }
        @keyframes float {
            0%, 100% { transform: translateY(0px) scale(1); }
            50% { transform: translateY(-12px) scale(1.02); }
        }
        .character.listening {
            animation: float 1.8s ease-in-out infinite;
            box-shadow: 0 12px 40px rgba(79, 195, 161, 0.35), 0 0 0 4px rgba(79, 195, 161, 0.15);
        }
        .character.speaking {
            animation: float 0.8s ease-in-out infinite;
            box-shadow: 0 12px 40px rgba(255, 138, 128, 0.35), 0 0 0 4px rgba(255, 138, 128, 0.15);
        }
        .character.thinking {
            animation: float 2.4s ease-in-out infinite;
            box-shadow: 0 12px 40px rgba(255, 213, 79, 0.30), 0 0 0 4px rgba(255, 213, 79, 0.12);
        }
        .sparkle {
            position: absolute;
            font-size: 14px;
            color: rgba(124, 92, 191, 0.25);
            pointer-events: none;
            animation: sparkle-drift 5s ease-in-out infinite;
        }
        .sparkle:nth-child(1) { top: -10px; left: 10px; animation-delay: 0s; }
        .sparkle:nth-child(2) { top: -6px; right: 0px; animation-delay: 1.6s; font-size: 10px; }
        .sparkle:nth-child(3) { bottom: 4px; left: -6px; animation-delay: 3.2s; font-size: 12px; }
        .sparkle:nth-child(4) { bottom: 0px; right: -4px; animation-delay: 0.8s; font-size: 16px; }
        @keyframes sparkle-drift {
            0%, 100% { transform: translate(0, 0) scale(1) rotate(0deg); opacity: 0.3; }
            50% { transform: translate(6px, -12px) scale(1.3) rotate(30deg); opacity: 0.8; }
        }
        .chat-area {
            flex: 1;
            min-height: 0;
            display: flex;
            flex-direction: column;
            background: rgba(255, 255, 255, 0.20);
            border-radius: 28px;
            padding: 16px 18px;
            backdrop-filter: blur(4px);
            border: 1px solid rgba(255, 255, 255, 0.25);
            overflow: hidden;
        }
        .messages {
            flex: 1;
            overflow-y: auto;
            display: flex;
            flex-direction: column;
            gap: 10px;
            padding-right: 6px;
            scroll-behavior: smooth;
        }
        .messages::-webkit-scrollbar { width: 4px; }
        .messages::-webkit-scrollbar-track { background: transparent; }
        .messages::-webkit-scrollbar-thumb { background: rgba(124, 92, 191, 0.25); border-radius: 10px; }
        .msg {
            max-width: 80%;
            padding: 10px 18px;
            border-radius: 22px;
            font-size: 14px;
            line-height: 1.5;
            font-weight: 500;
            animation: msg-in 0.35s ease-out;
            word-break: break-word;
        }
        .msg.user {
            align-self: flex-end;
            background: rgba(124, 92, 191, 0.20);
            color: #2d1d47;
            border-bottom-right-radius: 6px;
            backdrop-filter: blur(4px);
        }
        .msg.ai {
            align-self: flex-start;
            background: rgba(255, 255, 255, 0.50);
            color: #2d1d47;
            border-bottom-left-radius: 6px;
            backdrop-filter: blur(4px);
            border: 1px solid rgba(255, 255, 255, 0.30);
        }
        .msg .time {
            font-size: 10px;
            opacity: 0.5;
            margin-top: 4px;
            display: block;
            font-weight: 400;
        }
        @keyframes msg-in {
            0% { opacity: 0; transform: translateY(12px) scale(0.96); }
            100% { opacity: 1; transform: translateY(0) scale(1); }
        }
        .typing-indicator {
            display: none;
            align-self: flex-start;
            padding: 8px 18px;
            background: rgba(255, 255, 255, 0.40);
            border-radius: 22px;
            border-bottom-left-radius: 6px;
            gap: 6px;
            align-items: center;
            backdrop-filter: blur(4px);
        }
        .typing-indicator.show { display: flex; }
        .typing-indicator span {
            width: 8px;
            height: 8px;
            border-radius: 50%;
            background: #7c5cbf;
            display: inline-block;
            animation: typing-bounce 1.2s ease-in-out infinite;
        }
        .typing-indicator span:nth-child(2) { animation-delay: 0.2s; }
        .typing-indicator span:nth-child(3) { animation-delay: 0.4s; }
        @keyframes typing-bounce {
            0%, 60%, 100% { transform: translateY(0); opacity: 0.3; }
            30% { transform: translateY(-8px); opacity: 1; }
        }
        .input-bar {
            display: flex;
            align-items: center;
            gap: 10px;
            padding-top: 12px;
            flex-shrink: 0;
            border-top: 1px solid rgba(255, 255, 255, 0.15);
            margin-top: 4px;
        }
        .input-bar input {
            flex: 1;
            padding: 12px 20px;
            border: none;
            border-radius: 40px;
            background: rgba(255, 255, 255, 0.45);
            backdrop-filter: blur(4px);
            font-family: 'Quicksand', sans-serif;
            font-size: 14px;
            font-weight: 500;
            color: #2d1d47;
            outline: none;
            transition: all 0.25s ease;
            border: 1px solid rgba(255, 255, 255, 0.20);
        }
        .input-bar input::placeholder { color: rgba(45, 29, 71, 0.40); font-weight: 400; }
        .input-bar input:focus {
            background: rgba(255, 255, 255, 0.70);
            box-shadow: 0 4px 20px rgba(124, 92, 191, 0.10);
            border-color: rgba(124, 92, 191, 0.20);
        }
        .input-bar button {
            width: 46px;
            height: 46px;
            border-radius: 50%;
            border: none;
            background: rgba(124, 92, 191, 0.20);
            color: #4a2f6b;
            font-size: 18px;
            cursor: pointer;
            transition: all 0.25s ease;
            backdrop-filter: blur(4px);
            display: flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
            border: 1px solid rgba(255, 255, 255, 0.15);
        }
        .input-bar button:hover { background: rgba(124, 92, 191, 0.35); transform: scale(1.05); }
        .input-bar button.primary {
            background: #7c5cbf;
            color: #fff;
            box-shadow: 0 4px 16px rgba(124, 92, 191, 0.30);
        }
        .input-bar button.primary:hover { background: #6b4c9a; transform: scale(1.05); }
        .input-bar button.voice-active {
            background: #4fc3a1;
            color: #fff;
            box-shadow: 0 4px 16px rgba(79, 195, 161, 0.35);
            animation: pulse-voice 1.2s ease-in-out infinite;
        }
        @keyframes pulse-voice {
            0%, 100% { box-shadow: 0 4px 16px rgba(79, 195, 161, 0.35); }
            50% { box-shadow: 0 4px 32px rgba(79, 195, 161, 0.60); }
        }
        .settings-overlay {
            position: absolute;
            inset: 0;
            background: rgba(0, 0, 0, 0.15);
            backdrop-filter: blur(6px);
            -webkit-backdrop-filter: blur(6px);
            z-index: 100;
            display: none;
            align-items: center;
            justify-content: center;
            padding: 20px;
            border-radius: 48px;
            opacity: 0;
            transition: opacity 0.35s ease;
        }
        .settings-overlay.open { display: flex; opacity: 1; }
        .settings-panel {
            background: rgba(255, 255, 255, 0.75);
            backdrop-filter: blur(30px);
            -webkit-backdrop-filter: blur(30px);
            border-radius: 40px;
            padding: 32px 36px;
            max-width: 560px;
            width: 100%;
            max-height: 90vh;
            overflow-y: auto;
            border: 1px solid rgba(255, 255, 255, 0.50);
            box-shadow: 0 30px 80px rgba(60, 40, 100, 0.20);
            transform: scale(0.95) translateY(20px);
            transition: transform 0.35s cubic-bezier(0.34, 1.56, 0.64, 1);
        }
        .settings-overlay.open .settings-panel { transform: scale(1) translateY(0); }
        .settings-panel::-webkit-scrollbar { width: 4px; }
        .settings-panel::-webkit-scrollbar-thumb { background: rgba(124, 92, 191, 0.25); border-radius: 10px; }
        .settings-panel .close-settings {
            float: right;
            background: none;
            border: none;
            font-size: 22px;
            color: #4a2f6b;
            cursor: pointer;
            padding: 4px;
            transition: transform 0.2s;
        }
        .settings-panel .close-settings:hover { transform: rotate(90deg); }
        .settings-panel h2 {
            font-size: 22px;
            font-weight: 700;
            color: #2d1d47;
            margin-bottom: 6px;
        }
        .settings-panel .sub {
            font-size: 13px;
            color: rgba(45, 29, 71, 0.50);
            margin-bottom: 24px;
        }
        .settings-tabs {
            display: flex;
            gap: 6px;
            margin-bottom: 24px;
            background: rgba(255, 255, 255, 0.30);
            border-radius: 30px;
            padding: 4px;
            border: 1px solid rgba(255, 255, 255, 0.20);
        }
        .settings-tabs button {
            flex: 1;
            padding: 8px 12px;
            border: none;
            border-radius: 30px;
            background: transparent;
            font-family: 'Quicksand', sans-serif;
            font-weight: 600;
            font-size: 13px;
            color: rgba(45, 29, 71, 0.50);
            cursor: pointer;
            transition: all 0.25s ease;
        }
        .settings-tabs button.active {
            background: rgba(124, 92, 191, 0.15);
            color: #4a2f6b;
            box-shadow: 0 2px 8px rgba(124, 92, 191, 0.08);
        }
        .settings-tabs button:hover { color: #2d1d47; }
        .setting-group { display: none; animation: fade-up 0.3s ease; }
        .setting-group.active { display: block; }
        @keyframes fade-up {
            0% { opacity: 0; transform: translateY(8px); }
            100% { opacity: 1; transform: translateY(0); }
        }
        .setting-item { margin-bottom: 18px; }
        .setting-item label {
            display: block;
            font-size: 13px;
            font-weight: 600;
            color: #2d1d47;
            margin-bottom: 4px;
        }
        .setting-item .desc {
            font-size: 12px;
            color: rgba(45, 29, 71, 0.45);
            margin-bottom: 6px;
        }
        .setting-item select,
        .setting-item input[type="range"] {
            width: 100%;
            padding: 8px 14px;
            border-radius: 20px;
            border: 1px solid rgba(255, 255, 255, 0.30);
            background: rgba(255, 255, 255, 0.40);
            font-family: 'Quicksand', sans-serif;
            font-weight: 500;
            color: #2d1d47;
            outline: none;
            transition: all 0.2s;
            font-size: 13px;
            backdrop-filter: blur(4px);
        }
        .setting-item select:focus,
        .setting-item input[type="range"]:focus {
            border-color: rgba(124, 92, 191, 0.30);
            background: rgba(255, 255, 255, 0.60);
        }
        .setting-item select option { background: #fff; }
        .setting-item input[type="range"] {
            padding: 0;
            height: 6px;
            border-radius: 10px;
            -webkit-appearance: none;
            appearance: none;
            background: rgba(124, 92, 191, 0.15);
        }
        .setting-item input[type="range"]::-webkit-slider-thumb {
            -webkit-appearance: none;
            appearance: none;
            width: 18px;
            height: 18px;
            border-radius: 50%;
            background: #7c5cbf;
            cursor: pointer;
            box-shadow: 0 2px 8px rgba(124, 92, 191, 0.25);
        }
        .setting-item input[type="range"]::-moz-range-thumb {
            width: 18px;
            height: 18px;
            border-radius: 50%;
            background: #7c5cbf;
            cursor: pointer;
            border: none;
        }
        .range-row {
            display: flex;
            align-items: center;
            gap: 12px;
        }
        .range-row .val {
            font-weight: 600;
            color: #4a2f6b;
            min-width: 36px;
            font-size: 14px;
        }
        .setting-item .test-btn {
            margin-top: 6px;
            padding: 6px 18px;
            border-radius: 30px;
            border: none;
            background: rgba(124, 92, 191, 0.12);
            color: #4a2f6b;
            font-weight: 600;
            font-size: 12px;
            cursor: pointer;
            transition: all 0.2s;
            font-family: 'Quicksand', sans-serif;
        }
        .setting-item .test-btn:hover { background: rgba(124, 92, 191, 0.25); }
        .setting-item .color-options {
            display: flex;
            gap: 10px;
            flex-wrap: wrap;
        }
        .setting-item .color-options button {
            width: 32px;
            height: 32px;
            border-radius: 50%;
            border: 2px solid transparent;
            cursor: pointer;
            transition: all 0.2s;
            outline: none;
        }
        .setting-item .color-options button.active {
            border-color: #2d1d47;
            transform: scale(1.15);
            box-shadow: 0 0 0 3px rgba(124, 92, 191, 0.15);
        }
        .setting-item .color-options button:hover { transform: scale(1.08); }
        .reset-btn {
            padding: 8px 24px;
            border-radius: 30px;
            border: 1px solid rgba(255, 100, 100, 0.20);
            background: rgba(255, 100, 100, 0.06);
            color: #b34a4a;
            font-weight: 600;
            font-size: 13px;
            cursor: pointer;
            transition: all 0.2s;
            font-family: 'Quicksand', sans-serif;
        }
        .reset-btn:hover { background: rgba(255, 100, 100, 0.12); border-color: rgba(255, 100, 100, 0.30); }
        @media (max-width: 700px) {
            .app-container { height: 96vh; max-height: none; border-radius: 28px; padding: 0; }
            .header { padding: 14px 18px; flex-wrap: wrap; gap: 8px; }
            .logo { font-size: 18px; }
            .status-badge { font-size: 10px; padding: 4px 12px; }
            .main-content { padding: 12px 14px 6px; }
            .avatar-wrapper { width: 100px; height: 100px; }
            .character { width: 100px; height: 100px; }
            .avatar-wrapper .ring:nth-child(1) { width: 130px; height: 130px; }
            .avatar-wrapper .ring:nth-child(2) { width: 155px; height: 155px; }
            .avatar-wrapper .ring:nth-child(3) { width: 180px; height: 180px; }
            .eye { width: 20px; height: 24px; }
            .eye .pupil { width: 9px; height: 11px; }
            .mouth { width: 22px; height: 10px; }
            .chat-area { padding: 12px 14px; border-radius: 20px; }
            .msg { font-size: 13px; padding: 8px 14px; max-width: 88%; }
            .settings-panel { padding: 24px 20px; margin: 10px; border-radius: 28px; }
            .settings-panel h2 { font-size: 19px; }
        }
        @media (max-width: 420px) {
            .header-actions .status-badge { display: none; }
            .avatar-wrapper { width: 80px; height: 80px; }
            .character { width: 80px; height: 80px; }
            .avatar-wrapper .ring:nth-child(1) { width: 100px; height: 100px; }
            .avatar-wrapper .ring:nth-child(2) { width: 120px; height: 120px; }
            .avatar-wrapper .ring:nth-child(3) { width: 140px; height: 140px; }
            .eye { width: 16px; height: 20px; }
            .eye .pupil { width: 7px; height: 9px; }
            .mouth { width: 18px; height: 8px; margin-top: 6px; }
            .main-content { gap: 10px; padding-inline: 10px; }
            .chat-area { padding: 10px; }
            .input-bar { gap: 6px; }
            .input-bar input { min-width: 0; padding-inline: 14px; }
            .input-bar button { width: 42px; height: 42px; }
        }
        button, input, select { -webkit-tap-highlight-color: transparent; }
        button:focus-visible, input:focus-visible, select:focus-visible {
            outline: 3px solid rgba(124, 92, 191, 0.35);
            outline-offset: 3px;
        }
        button:disabled, input:disabled, select:disabled { cursor: not-allowed; }
        .settings-panel input[type="text"] { transition: all 0.2s ease; }
        .settings-panel input[type="text"]:focus {
            background: rgba(255, 255, 255, 0.65) !important;
            border-color: rgba(124, 92, 191, 0.28) !important;
            box-shadow: 0 4px 16px rgba(124, 92, 191, 0.10);
        }
        .typing-indicator::before { content: 'Vibe ai is thinking'; margin-right: 6px; font-size: 11px; color: rgba(45, 29, 71, 0.55); }
        .msg.ai { box-shadow: 0 3px 12px rgba(75, 49, 112, 0.05); }
        .msg.user { box-shadow: 0 3px 12px rgba(124, 92, 191, 0.08); }
        @media (prefers-reduced-motion: reduce) {
            *, *::before, *::after { animation-duration: 0.01ms !important; animation-iteration-count: 1 !important; scroll-behavior: auto !important; transition-duration: 0.01ms !important; }
        }
    </style>
</head>
<body>

    <div class="app-container" id="app">

        <!-- ─── HEADER ─── -->
        <header class="header">
            <div class="logo" aria-label="Vibe ai home">
                <i class="fas fa-sparkles" aria-hidden="true"></i>
                <span>Vibe ai</span>
            </div>
            <div class="header-actions">
                <span class="status-badge" id="statusBadge" role="status" aria-live="polite">
                    <span class="dot" id="statusDot"></span>
                    <span id="statusText">idle</span>
                </span>
                <button class="settings-btn" id="settingsToggle" aria-label="Settings">
                    <i class="fas fa-sliders-h"></i>
                </button>
            </div>
        </header>

        <!-- ─── MAIN ─── -->
        <div class="main-content">

            <!-- Avatar -->
            <div class="avatar-area">
                <div class="avatar-wrapper">
                    <div class="ring"></div>
                    <div class="ring"></div>
                    <div class="ring"></div>
                    <span class="sparkle">✦</span>
                    <span class="sparkle">✧</span>
                    <span class="sparkle">✦</span>
                    <span class="sparkle">✧</span>

                    <div class="character" id="character">
                        <div class="face">
                            <div class="eyes">
                                <div class="eye" id="eyeL">
                                    <div class="pupil" id="pupilL"></div>
                                </div>
                                <div class="eye" id="eyeR">
                                    <div class="pupil" id="pupilR"></div>
                                </div>
                            </div>
                            <div class="mouth" id="mouth"></div>
                            <div class="blush left"></div>
                            <div class="blush right"></div>
                        </div>
                    </div>
                </div>
            </div>

            <!-- Chat -->
            <div class="chat-area">
                <div class="messages" id="messages" role="log" aria-live="polite" aria-label="Conversation">
                    <div class="msg ai">
                        Hello, I'm Vibe ai. How can I brighten your day? ✨
                        <span class="time">just now</span>
                    </div>
                </div>
                <div class="typing-indicator" id="typingIndicator" role="status" aria-live="polite" aria-label="Vibe ai is thinking">
                    <span></span><span></span><span></span>
                </div>
                <div class="input-bar">
                    <input type="text" id="chatInput" placeholder="Type a message…" />
                    <button id="voiceBtn" aria-label="Voice input">
                        <i class="fas fa-microphone"></i>
                    </button>
                    <button class="primary" id="sendBtn" aria-label="Send">
                        <i class="fas fa-paper-plane"></i>
                    </button>
                </div>
            </div>
        </div>

        <!-- ─── SETTINGS OVERLAY ─── -->
        <div class="settings-overlay" id="settingsOverlay" role="dialog" aria-modal="true" aria-labelledby="settingsTitle" aria-hidden="true">
            <div class="settings-panel">
                <button class="close-settings" id="closeSettings" aria-label="Close settings"><i class="fas fa-times" aria-hidden="true"></i></button>
                <h2 id="settingsTitle">settings</h2>
                <p class="sub">tune your Vibe ai experience</p>

                <div class="settings-tabs">
                    <button class="active" data-tab="voice">voice</button>
                    <button data-tab="appearance">appearance</button>
                    <button data-tab="general">general</button>
                </div>

                <!-- VOICE -->
                <div class="setting-group active" id="tab-voice">
                    <div class="setting-item">
                        <label>voice</label>
                        <div class="desc">choose a voice for Vibe ai</div>
                        <select id="voiceSelect"></select>
                    </div>
                    <div class="setting-item">
                        <label>speed</label>
                        <div class="range-row">
                            <input type="range" id="rateSlider" min="0.5" max="2.0" step="0.1" value="1.0" />
                            <span class="val" id="rateVal">1.0</span>
                        </div>
                    </div>
                    <div class="setting-item">
                        <label>pitch</label>
                        <div class="range-row">
                            <input type="range" id="pitchSlider" min="0.5" max="2.0" step="0.1" value="1.0" />
                            <span class="val" id="pitchVal">1.0</span>
                        </div>
                    </div>
                    <div class="setting-item">
                        <label>volume</label>
                        <div class="range-row">
                            <input type="range" id="volumeSlider" min="0.0" max="1.0" step="0.05" value="0.9" />
                            <span class="val" id="volumeVal">0.9</span>
                        </div>
                    </div>
                    <button class="test-btn" id="testVoiceBtn"><i class="fas fa-play"></i> test voice</button>
                </div>

                <!-- APPEARANCE -->
                <div class="setting-group" id="tab-appearance">
                    <div class="setting-item">
                        <label>accent color</label>
                        <div class="desc">change the vibe</div>
                        <div class="color-options" id="colorOptions">
                            <button style="background:#7c5cbf;" data-color="#7c5cbf" class="active"></button>
                            <button style="background:#4fc3a1;" data-color="#4fc3a1"></button>
                            <button style="background:#ff8a80;" data-color="#ff8a80"></button>
                            <button style="background:#ffd54f;" data-color="#ffd54f"></button>
                            <button style="background:#82b1ff;" data-color="#82b1ff"></button>
                            <button style="background:#f06292;" data-color="#f06292"></button>
                        </div>
                    </div>
                    <div class="setting-item">
                        <label>animation speed</label>
                        <div class="range-row">
                            <input type="range" id="animSpeedSlider" min="0.5" max="2.0" step="0.1" value="1.0" />
                            <span class="val" id="animSpeedVal">1.0</span>
                        </div>
                    </div>
                </div>

                <!-- GENERAL -->
                <div class="setting-group" id="tab-general">
                    <div class="setting-item">
                        <label>agent name</label>
                        <div class="desc">what would you like to call me?</div>
                        <input type="text" id="agentNameInput" value="Vibe ai" style="width:100%;padding:8px 14px;border-radius:20px;border:1px solid rgba(255,255,255,0.30);background:rgba(255,255,255,0.40);font-family:'Quicksand',sans-serif;font-weight:500;color:#2d1d47;outline:none;font-size:13px;" />
                    </div>
                    <div class="setting-item">
                        <label>language</label>
                        <div class="desc">currently only English is supported</div>
                        <select id="langSelect" disabled style="opacity:0.6;">
                            <option value="en">English</option>
                        </select>
                    </div>
                    <div style="margin-top:12px;">
                        <button class="reset-btn" id="resetDefaults"><i class="fas fa-undo-alt"></i> reset defaults</button>
                    </div>
                </div>
            </div>
        </div>

    </div>

    <script>
        (function() {
            'use strict';

            // ─── DOM refs ───
            const character = document.getElementById('character');
            const mouth = document.getElementById('mouth');
            const pupilL = document.getElementById('pupilL');
            const pupilR = document.getElementById('pupilR');
            const eyeL = document.getElementById('eyeL');
            const eyeR = document.getElementById('eyeR');
            const messages = document.getElementById('messages');
            const chatInput = document.getElementById('chatInput');
            const sendBtn = document.getElementById('sendBtn');
            const voiceBtn = document.getElementById('voiceBtn');
            const statusText = document.getElementById('statusText');
            const statusDot = document.getElementById('statusDot');
            const statusBadge = document.getElementById('statusBadge');
            const typingIndicator = document.getElementById('typingIndicator');

            const settingsToggle = document.getElementById('settingsToggle');
            const settingsOverlay = document.getElementById('settingsOverlay');
            const closeSettings = document.getElementById('closeSettings');
            const voiceSelect = document.getElementById('voiceSelect');
            const rateSlider = document.getElementById('rateSlider');
            const pitchSlider = document.getElementById('pitchSlider');
            const volumeSlider = document.getElementById('volumeSlider');
            const rateVal = document.getElementById('rateVal');
            const pitchVal = document.getElementById('pitchVal');
            const volumeVal = document.getElementById('volumeVal');
            const testVoiceBtn = document.getElementById('testVoiceBtn');
            const agentNameInput = document.getElementById('agentNameInput');
            const resetDefaults = document.getElementById('resetDefaults');
            const animSpeedSlider = document.getElementById('animSpeedSlider');
            const animSpeedVal = document.getElementById('animSpeedVal');
            const colorOptions = document.getElementById('colorOptions');

            // ─── state ───
            let isListening = false;
            let isSpeaking = false;
            let isThinking = false;
            let recognition = null;
            let synth = window.speechSynthesis;
            let currentUtterance = null;
            let agentName = 'Vibe ai';
            let accentColor = '#7c5cbf';
            let animSpeed = 1.0;

            // ─── speech synthesis helpers ───
            function getVoices() { return synth.getVoices(); }

            function populateVoiceList() {
                const voices = getVoices();
                voiceSelect.innerHTML = '';
                const defaultIndex = voices.findIndex(v => v.lang.startsWith('en') && v.default) || 0;
                voices.forEach((v, i) => {
                    const opt = document.createElement('option');
                    opt.value = i;
                    opt.textContent = v.name + ' (' + v.lang + ')';
                    if (i === defaultIndex || (i === 0 && defaultIndex === -1)) opt.selected = true;
                    voiceSelect.appendChild(opt);
                });
                if (voices.length === 0) {
                    const opt = document.createElement('option');
                    opt.value = '-1';
                    opt.textContent = 'No voices available';
                    voiceSelect.appendChild(opt);
                }
            }

            if (synth) {
                synth.onvoiceschanged = function() { populateVoiceList(); };
                setTimeout(populateVoiceList, 300);
            }

            function speak(text, callback) {
                if (!synth) return;
                if (currentUtterance) { synth.cancel(); currentUtterance = null; }
                const voices = getVoices();
                const idx = parseInt(voiceSelect.value);
                const utterance = new SpeechSynthesisUtterance(text);
                if (idx >= 0 && idx < voices.length) utterance.voice = voices[idx];
                utterance.rate = parseFloat(rateSlider.value);
                utterance.pitch = parseFloat(pitchSlider.value);
                utterance.volume = parseFloat(volumeSlider.value);
                utterance.lang = 'en-US';

                utterance.onstart = function() {
                    isSpeaking = true;
                    setStatus('speaking', 'speaking…');
                    character.classList.add('speaking');
                    character.classList.remove('listening', 'thinking');
                    mouth.classList.add('speaking');
                    mouth.classList.remove('happy', 'thinking');
                };
                utterance.onend = function() {
                    isSpeaking = false;
                    setStatus('idle', 'idle');
                    character.classList.remove('speaking', 'listening', 'thinking');
                    mouth.classList.remove('speaking', 'thinking');
                    mouth.classList.add('happy');
                    currentUtterance = null;
                    if (callback) callback();
                };
                utterance.onerror = function() {
                    isSpeaking = false;
                    setStatus('idle', 'idle');
                    character.classList.remove('speaking', 'listening', 'thinking');
                    mouth.classList.remove('speaking', 'thinking');
                    mouth.classList.add('happy');
                    currentUtterance = null;
                    if (callback) callback();
                };

                currentUtterance = utterance;
                synth.speak(utterance);
            }

            // ─── status ───
            function setStatus(type, label) {
                statusDot.className = 'dot';
                if (type === 'listening') statusDot.classList.add('listening');
                else if (type === 'speaking') statusDot.classList.add('speaking');
                else if (type === 'thinking') statusDot.classList.add('thinking');
                statusText.textContent = label;
            }

            // ─── add message ───
            function addMessage(text, sender, isHtml = false) {
                const div = document.createElement('div');
                div.className = 'msg ' + sender;
                if (isHtml) div.innerHTML = text;
                else div.textContent = text;
                const time = document.createElement('span');
                time.className = 'time';
                time.textContent = new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
                div.appendChild(time);
                messages.appendChild(div);
                messages.scrollTop = messages.scrollHeight;
            }

            // ─── show typing ───
            function showTyping(show) {
                typingIndicator.classList.toggle('show', show);
                if (show) messages.scrollTop = messages.scrollHeight;
            }

            // ─── AI response via tgpt ───
            function askAI(prompt, callback) {
                fetch('/ask', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ prompt: prompt })
                })
                .then(res => {
                    if (!res.ok) throw new Error('Server error: ' + res.status);
                    return res.json();
                })
                .then(data => {
                    callback(null, data.response);
                })
                .catch(err => {
                    callback(err, null);
                });
            }

            // ─── handle user input ───
            function handleUserInput(text) {
                text = text.trim();
                if (!text) return;
                addMessage(text, 'user');
                chatInput.value = '';

                showTyping(true);
                setStatus('thinking', 'thinking…');
                character.classList.add('thinking');
                character.classList.remove('listening', 'speaking');
                mouth.classList.add('thinking');
                mouth.classList.remove('speaking', 'happy');
                isThinking = true;

                askAI(text, (err, reply) => {
                    isThinking = false;
                    showTyping(false);
                    character.classList.remove('thinking');
                    mouth.classList.remove('thinking');
                    mouth.classList.add('happy');

                    if (err) {
                        reply = "I'm sorry, I couldn't reach the AI engine. Please check the server.";
                        console.error('tgpt error:', err);
                    }

                    addMessage(reply, 'ai');
                    speak(reply, () => {
                        setStatus('idle', 'idle');
                        character.classList.remove('speaking', 'listening', 'thinking');
                        mouth.classList.remove('speaking', 'thinking');
                        mouth.classList.add('happy');
                    });
                });
            }

            // ─── voice recognition ───
            function initRecognition() {
                const SpeechRecognition = window.SpeechRecognition || window.webkitSpeechRecognition;
                if (!SpeechRecognition) {
                    voiceBtn.style.opacity = '0.4';
                    voiceBtn.title = 'Voice recognition not supported';
                    return;
                }
                recognition = new SpeechRecognition();
                recognition.lang = 'en-US';
                recognition.interimResults = false;
                recognition.continuous = false;

                recognition.onstart = function() {
                    isListening = true;
                    setStatus('listening', 'listening…');
                    character.classList.add('listening');
                    character.classList.remove('speaking', 'thinking');
                    mouth.classList.remove('speaking', 'thinking');
                    mouth.classList.add('happy');
                    voiceBtn.classList.add('voice-active');
                };

                recognition.onresult = function(event) {
                    const last = event.results.length - 1;
                    const transcript = event.results[last][0].transcript;
                    chatInput.value = transcript;
                    handleUserInput(transcript);
                };

                recognition.onerror = function(event) {
                    if (event.error === 'not-allowed') setStatus('idle', 'mic blocked');
                    else setStatus('idle', 'idle');
                    isListening = false;
                    voiceBtn.classList.remove('voice-active');
                    character.classList.remove('listening');
                };

                recognition.onend = function() {
                    isListening = false;
                    voiceBtn.classList.remove('voice-active');
                    if (!isSpeaking && !isThinking) {
                        setStatus('idle', 'idle');
                        character.classList.remove('listening');
                    }
                };
            }

            function toggleListening() {
                if (!recognition) {
                    initRecognition();
                    if (!recognition) return;
                }
                if (isListening) {
                    recognition.stop();
                    isListening = false;
                    voiceBtn.classList.remove('voice-active');
                    character.classList.remove('listening');
                    if (!isSpeaking && !isThinking) setStatus('idle', 'idle');
                    return;
                }
                try { recognition.start(); } catch (e) {}
            }

            // ─── eye tracking ───
            document.addEventListener('mousemove', function(e) {
                const rect = character.getBoundingClientRect();
                const cx = rect.left + rect.width / 2;
                const cy = rect.top + rect.height / 2;
                const dx = (e.clientX - cx) / rect.width;
                const dy = (e.clientY - cy) / rect.height;
                const maxMove = 4;
                const moveX = Math.max(-maxMove, Math.min(maxMove, dx * maxMove * 1.2));
                const moveY = Math.max(-maxMove, Math.min(maxMove, dy * maxMove * 1.2));
                pupilL.style.transform = 'translate(' + moveX + 'px, ' + moveY + 'px)';
                pupilR.style.transform = 'translate(' + moveX + 'px, ' + moveY + 'px)';
            });

            // ─── blink ───
            function blink() {
                eyeL.style.transform = 'scaleY(0.1)';
                eyeR.style.transform = 'scaleY(0.1)';
                setTimeout(() => {
                    eyeL.style.transform = 'scaleY(1)';
                    eyeR.style.transform = 'scaleY(1)';
                }, 120);
            }
            setInterval(blink, 3200 + Math.random() * 2000);

            // ─── event listeners ───
            sendBtn.addEventListener('click', function() { handleUserInput(chatInput.value); });
            chatInput.addEventListener('keydown', function(e) {
                if (e.key === 'Enter' && !e.shiftKey && !e.isComposing && e.keyCode !== 229) {
                    e.preventDefault();
                    handleUserInput(chatInput.value);
                }
            });
            voiceBtn.addEventListener('click', toggleListening);

            function setSettingsOpen(open) {
                settingsOverlay.classList.toggle('open', open);
                settingsToggle.classList.toggle('active', open);
                settingsOverlay.setAttribute('aria-hidden', String(!open));
                if (open) closeSettings.focus();
                else settingsToggle.focus();
            }

            settingsToggle.addEventListener('click', function() {
                setSettingsOpen(!settingsOverlay.classList.contains('open'));
            });
            closeSettings.addEventListener('click', function() { setSettingsOpen(false); });
            settingsOverlay.addEventListener('click', function(e) {
                if (e.target === this) setSettingsOpen(false);
            });
            document.addEventListener('keydown', function(e) {
                if (e.key === 'Escape' && settingsOverlay.classList.contains('open')) setSettingsOpen(false);
            });

            document.querySelectorAll('.settings-tabs button').forEach(btn => {
                btn.addEventListener('click', function() {
                    document.querySelectorAll('.settings-tabs button').forEach(b => b.classList.remove('active'));
                    this.classList.add('active');
                    const tab = this.dataset.tab;
                    document.querySelectorAll('.setting-group').forEach(g => g.classList.remove('active'));
                    document.getElementById('tab-' + tab).classList.add('active');
                });
            });

            rateSlider.addEventListener('input', function() { rateVal.textContent = parseFloat(this.value).toFixed(1); });
            pitchSlider.addEventListener('input', function() { pitchVal.textContent = parseFloat(this.value).toFixed(1); });
            volumeSlider.addEventListener('input', function() { volumeVal.textContent = parseFloat(this.value).toFixed(2); });

            animSpeedSlider.addEventListener('input', function() {
                animSpeed = parseFloat(this.value);
                animSpeedVal.textContent = animSpeed.toFixed(1);
                updateAnimationSpeed(animSpeed);
            });

            function updateAnimationSpeed(speed) {
                const char = document.querySelector('.character');
                const rings = document.querySelectorAll('.ring');
                const sparkles = document.querySelectorAll('.sparkle');
                char.style.animationDuration = (3.6 / speed) + 's';
                rings.forEach((r, i) => {
                    const base = [4, 4, 4];
                    r.style.animationDuration = (base[i] / speed) + 's';
                });
                sparkles.forEach((s, i) => {
                    const base = [5, 5, 5, 5];
                    s.style.animationDuration = (base[i] / speed) + 's';
                });
            }

            colorOptions.querySelectorAll('button').forEach(btn => {
                btn.addEventListener('click', function() {
                    colorOptions.querySelectorAll('button').forEach(b => b.classList.remove('active'));
                    this.classList.add('active');
                    accentColor = this.dataset.color;
                    document.documentElement.style.setProperty('--accent', accentColor);
                    const c = document.querySelector('.character');
                    c.style.background = 'linear-gradient(145deg, ' + accentColor + 'cc, ' + accentColor + ')';
                    document.querySelector('.input-bar .primary').style.background = accentColor;
                    document.querySelector('.input-bar .primary').style.boxShadow = '0 4px 16px ' + accentColor + '55';
                });
            });

            testVoiceBtn.addEventListener('click', function() {
                const name = agentNameInput.value.trim() || 'Vibe ai';
                speak("Hello, I'm " + name + ". This is my voice. Isn't it lovely?");
            });

            agentNameInput.addEventListener('change', function() {
                agentName = this.value.trim() || 'Vibe ai';
                document.querySelector('.logo span').textContent = agentName;
            });

            resetDefaults.addEventListener('click', function() {
                rateSlider.value = '1.0'; rateVal.textContent = '1.0';
                pitchSlider.value = '1.0'; pitchVal.textContent = '1.0';
                volumeSlider.value = '0.9'; volumeVal.textContent = '0.9';
                animSpeedSlider.value = '1.0'; animSpeedVal.textContent = '1.0';
                animSpeed = 1.0; updateAnimationSpeed(1.0);
                agentNameInput.value = 'Vibe ai';
                agentName = 'Vibe ai';
                document.querySelector('.logo span').textContent = 'Vibe ai';
                colorOptions.querySelectorAll('button').forEach(b => b.classList.remove('active'));
                const defaultColor = document.querySelector('button[data-color="#7c5cbf"]');
                if (defaultColor) defaultColor.classList.add('active');
                accentColor = '#7c5cbf';
                document.querySelector('.character').style.background = 'linear-gradient(145deg, #c9b5e8, #a889d4)';
                document.querySelector('.input-bar .primary').style.background = '#7c5cbf';
                document.querySelector('.input-bar .primary').style.boxShadow = '0 4px 16px rgba(124, 92, 191, 0.30)';
                const voices = getVoices();
                if (voices.length > 0) {
                    const defaultIdx = voices.findIndex(v => v.lang.startsWith('en') && v.default);
                    if (defaultIdx >= 0) voiceSelect.value = defaultIdx;
                    else if (voices.length > 0) voiceSelect.value = '0';
                }
                addMessage('ai', 'Settings reset to defaults. ✨');
            });

            // ─── init ───
            function init() {
                initRecognition();
                setStatus('idle', 'idle');
                setTimeout(populateVoiceList, 500);
                const defaultColor = document.querySelector('button[data-color="#7c5cbf"]');
                if (defaultColor) defaultColor.classList.add('active');
                updateAnimationSpeed(1.0);
                agentName = agentNameInput.value.trim() || 'Vibe ai';
                document.querySelector('.logo span').textContent = agentName;
                setTimeout(() => {
                    const voices = getVoices();
                    if (voices.length > 0) {
                        const en = voices.findIndex(v => v.lang.startsWith('en') && v.default);
                        if (en >= 0) voiceSelect.value = en;
                    }
                }, 800);
                console.log('✨ Vibe ai with tgpt engine is ready!');
            }

            init();

        })();
    </script>
</body>
</html>
'''

class VibeAIHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/' or self.path == '/vibe-ai.html':
            self.send_response(200)
            self.send_header('Content-type', 'text/html')
            self.end_headers()
            self.wfile.write(HTML_PAGE.encode('utf-8'))
        else:
            self.send_error(404)

    def do_POST(self):
        if self.path == '/ask':
            try:
                content_length = int(self.headers['Content-Length'])
                post_data = self.rfile.read(content_length)
                data = json.loads(post_data)
                prompt = data.get('prompt', '').strip()
                if not prompt:
                    self.send_error(400, "Missing prompt")
                    return

                # Try to run tgpt with different argument styles
                try:
                    result = subprocess.run(['tgpt', prompt], capture_output=True, text=True, timeout=90)
                except FileNotFoundError:
                    try:
                        result = subprocess.run(['tgpt', '-p', prompt], capture_output=True, text=True, timeout=90)
                    except FileNotFoundError:
                        self.send_error(500, "tgpt command not found. Please install it.")
                        return

                if result.returncode != 0:
                    error_msg = result.stderr.strip() or "tgpt returned an error."
                    self.send_error(500, error_msg)
                    return

                reply = result.stdout.strip()
                if not reply:
                    reply = "I'm not sure what to say. Could you rephrase that?"

                self.send_response(200)
                self.send_header('Content-type', 'application/json')
                self.end_headers()
                self.wfile.write(json.dumps({'response': reply}).encode('utf-8'))

            except json.JSONDecodeError:
                self.send_error(400, "Invalid JSON")
            except subprocess.TimeoutExpired:
                self.send_error(504, "tgpt took too long to respond.")
            except Exception as e:
                self.send_error(500, f"Server error: {str(e)}")
        else:
            self.send_error(404)

def run():
    port = 8080
    server = http.server.HTTPServer(("", port), VibeAIHandler)
    print(f"✨ Vibe ai with tgpt engine running on http://localhost:{port}/")
    print("Press Ctrl+C to stop.")
    server.serve_forever()

if __name__ == '__main__':
    run()
PYEOF

    # Launch server in background
    nohup python3 ~/vibe-server.py >> "$LOG_FILE" 2>&1 &
    local pid=$!
    echo $pid > "$PID_FILE"
    sleep 1

    if is_running; then
        echo "✅ ${SCRIPT_NAME} started successfully (PID: $(get_pid))."
        echo "🌐 Open http://localhost:${SERVER_PORT}/ in your browser."
    else
        echo "❌ Failed to start ${SCRIPT_NAME}. Check log: $LOG_FILE"
        return 1
    fi
}

# ─── stop ───────────────────────────────────────────────────
stop_server() {
    if ! is_running; then
        echo "ℹ️  ${SCRIPT_NAME} is not running."
        rm -f "$PID_FILE"
        return 0
    fi

    local pid=$(get_pid)
    echo "🛑 Stopping ${SCRIPT_NAME} (PID: $pid)..."
    kill "$pid" 2>/dev/null || true
    sleep 1
    if is_running; then
        kill -9 "$pid" 2>/dev/null || true
    fi
    rm -f "$PID_FILE"
    echo "✅ ${SCRIPT_NAME} stopped."
}

# ─── status ──────────────────────────────────────────────────
status_server() {
    if is_running; then
        echo "✅ ${SCRIPT_NAME} is running (PID: $(get_pid))."
        echo "🌐 Dashboard: http://localhost:${SERVER_PORT}/"
    else
        echo "❌ ${SCRIPT_NAME} is not running."
    fi
}

# ─── restart ──────────────────────────────────────────────────
restart_server() {
    stop_server
    start_server
}

# ─── main ──────────────────────────────────────────────────
case "$1" in
    start|"")
        start_server
        ;;
    stop)
        stop_server
        ;;
    status)
        status_server
        ;;
    restart)
        restart_server
        ;;
    help|--help|-h)
        print_help
        ;;
    *)
        echo "❌ Unknown command: $1"
        print_help
        exit 1
        ;;
esac
