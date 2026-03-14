#!/usr/bin/env bash
# setup-sudanese-mirror.sh
# Creates a simple local mirror viewer with user blocking (browser localStorage)
# Run with: bash setup-sudanese-mirror.sh   or   zsh setup-sudanese-mirror.sh

set -euo pipefail

echo "Setting up SudaneseOnline board/515 mirror viewer..."

# 1. Create project folder
mkdir -p sudanese-mirror
cd sudanese-mirror

# 2. Create requirements.txt
cat > requirements.txt << 'EOF'
flask==3.0.3
beautifulsoup4==4.12.3
EOF

# 3. Create main app file: app.py
cat > app.py << 'EOF'
from flask import Flask, render_template_string, request, jsonify, send_from_directory
from bs4 import BeautifulSoup
import os
import json
from pathlib import Path

app = Flask(__name__, static_folder='static', template_folder='templates')

# Folders
HTML_DIR = Path('html_files')
HTML_DIR.mkdir(exist_ok=True)

# Simple in-memory cache of parsed data (reloads on restart)
threads_cache = None

def parse_board_html(file_path):
    with open(file_path, 'r', encoding='utf-8', errors='replace') as f:
        soup = BeautifulSoup(f, 'html.parser')

    threads = []
    # IMPORTANT: You MUST adjust these selectors after inspecting the real HTML
    # Open the page in browser → Inspect a thread row → find classes/IDs
    # Common old-forum patterns (vBulletin-like from 2009 era)
    for row in soup.select('table tr, div.threadbit, li.thread, tr.thread'):  # try many
        title_tag = row.select_one('a[href*="msg/"], a[id*="thread_title"], td a')
        if not title_tag:
            continue

        title = title_tag.get_text(strip=True)
        url = title_tag['href']
        if not url.startswith('http'):
            url = 'https://sudaneseonline.com' + url.lstrip('.')

        starter = row.select_one('td span.username, a.username, span.username-colored')
        starter = starter.get_text(strip=True) if starter else 'Unknown'

        replies = row.select_one('td.replies, span.replies')
        replies = replies.get_text(strip=True) if replies else '0'

        lastpost = row.select_one('td.lastpost, span.lastpostdate')
        lastpost = lastpost.get_text(strip=True) if lastpost else ''

        threads.append({
            'title': title,
            'url': url,
            'starter': starter,
            'replies': replies,
            'lastpost': lastpost
        })

    return threads

@app.route('/')
def index():
    global threads_cache
    board_file = HTML_DIR / 'board_515.html'

    if not board_file.exists():
        return "<h1>Error</h1><p>Put board_515.html in html_files/ folder first.<br>Save from browser: Ctrl+S → Webpage, Complete</p>"

    if threads_cache is None:
        threads_cache = parse_board_html(board_file)

    # Very basic template with JS for blocking
    template = """
    <!DOCTYPE html>
    <html lang="en" dir="rtl">
    <head>
        <meta charset="UTF-8">
        <title>مرآة SudaneseOnline - قسم 515</title>
        <style>
            body { font-family: Arial, sans-serif; max-width: 1100px; margin: auto; padding: 20px; }
            .thread { border-bottom: 1px solid #ddd; padding: 10px 0; }
            .hidden { display: none !important; }
            button { margin-left: 10px; cursor: pointer; }
            #blocked-list { margin-top: 30px; border-top: 2px solid #aaa; padding-top: 10px; }
        </style>
    </head>
    <body>
        <h1>مرآة منتدى سودانيزاونلاين - القسم 515</h1>
        <p>آخر تحديث: عندما قمت بحفظ الملف يدوياً من المتصفح</p>
        <p><strong>ملاحظة:</strong> المحتوى من <a href="https://sudaneseonline.com/board/515.html" target="_blank">المصدر الأصلي</a></p>

        <div id="threads">
        {% for t in threads %}
            <div class="thread" data-starter="{{ t.starter }}">
                <strong><a href="{{ t.url }}" target="_blank">{{ t.title }}</a></strong><br>
                بدأ بواسطة: <span class="author">{{ t.starter }}</span> ·
                الردود: {{ t.replies }} ·
                آخر مشاركة: {{ t.lastpost }}
                <button onclick="toggleBlock('{{ t.starter }}')">إخفاء/إظهار هذا العضو</button>
            </div>
        {% endfor %}
        </div>

        <div id="blocked-list">
            <h3>الأعضاء المخفيين حالياً:</h3>
            <ul id="blocked-users"></ul>
            <button onclick="clearBlocks()">إظهار الجميع (مسح القائمة)</button>
        </div>

        <script>
            const BLOCK_KEY = 'sudanese_blocked_users';
            let blocked = JSON.parse(localStorage.getItem(BLOCK_KEY)) || [];

            function saveBlocks() {
                localStorage.setItem(BLOCK_KEY, JSON.stringify(blocked));
                updateList();
                filterThreads();
            }

            function updateList() {
                const ul = document.getElementById('blocked-users');
                ul.innerHTML = '';
                blocked.forEach(user => {
                    const li = document.createElement('li');
                    li.textContent = user;
                    const btn = document.createElement('button');
                    btn.textContent = 'إزالة';
                    btn.onclick = () => {
                        blocked = blocked.filter(u => u !== user);
                        saveBlocks();
                    };
                    li.appendChild(btn);
                    ul.appendChild(li);
                });
            }

            function filterThreads() {
                document.querySelectorAll('.thread').forEach(el => {
                    const author = el.dataset.starter;
                    if (blocked.includes(author)) {
                        el.classList.add('hidden');
                    } else {
                        el.classList.remove('hidden');
                    }
                });
            }

            function toggleBlock(user) {
                if (blocked.includes(user)) {
                    blocked = blocked.filter(u => u !== user);
                } else {
                    blocked.push(user);
                }
                saveBlocks();
            }

            function clearBlocks() {
                if (confirm('مسح كل المخفيين؟')) {
                    blocked = [];
                    saveBlocks();
                }
            }

            // Init
            updateList();
            filterThreads();
        </script>
    </body>
    </html>
    """

    return render_template_string(template, threads=threads_cache)

@app.route('/update', methods=['POST'])
def update():
    # For future: could accept pasted HTML via form, but for now manual file replace
    global threads_cache
    threads_cache = None  # force reload from file
    return jsonify({'status': 'reloaded'})

if __name__ == '__main__':
    print("Starting local mirror viewer...")
    print("1. Save https://sudaneseonline.com/board/515.html from your browser")
    print("   → Ctrl+S → Webpage, Complete → name it board_515.html")
    print("2. Move board_515.html into the 'html_files' folder created here")
    print("3. For threads: save individual thread pages the same way if you want links to work locally")
    app.run(debug=True, port=5001)
EOF

    # 4. Create empty folders
    mkdir -p html_files templates static

    # 5. Install dependencies
    echo ""
    echo "Installing Python packages (needs python3 + pip)..."
    python3 -m venv venv
    source venv/bin/activate
    pip install --upgrade pip
    pip install -r requirements.txt

    echo ""
    echo "Setup complete!"
    echo ""
    echo "Next steps:"
    echo "1. Save the board page from your browser:"
    echo "   Open https://sudaneseonline.com/board/515.html"
    echo "   Ctrl+S (or File → Save Page As...) → Webpage, Complete"
    echo "   Name the file: board_515.html"
    echo "   Move it into sudanese-mirror/html_files/"
    echo ""
    echo "2. Run the app:"
    echo "   cd sudanese-mirror"
    echo "   source venv/bin/activate"
    echo "   python app.py"
    echo ""
    echo "3. Open in browser: http://127.0.0.1:5001/"
    echo ""
    echo "4. To refresh: replace board_515.html with a newer save → restart app or click reload"
    echo ""
    echo "Note: The parser selectors are guesses (vBulletin-like). After first run,"
    echo "inspect the real HTML (browser DevTools) and update parse_board_html()"
    echo "in app.py with correct .select_one() selectors for title/author/etc."
    echo "If stuck, paste a snippet of one thread row HTML here and I'll fix it."
    echo ""
    echo "Enjoy your local mirror with per-browser blocking!"