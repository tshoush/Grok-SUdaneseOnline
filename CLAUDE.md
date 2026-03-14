# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Local mirror viewer for the SudaneseOnline forum (board/515) with browser-based user blocking. A single-file Flask app that parses saved HTML from the forum and serves it locally with filtering controls. Interface is in Arabic with RTL layout.

## Setup & Running

```bash
# Initial setup (creates sudanese-mirror/ directory with venv and dependencies)
bash setup.sh

# Run the app (after setup)
cd sudanese-mirror
source venv/bin/activate
python app.py
# Opens at http://127.0.0.1:5001/
```

## Architecture

Everything lives in `setup.sh`, which generates the entire project into `sudanese-mirror/`:

- **`app.py`** — Single-file Flask application containing:
  - `parse_board_html()` — BeautifulSoup parser using CSS selectors to extract threads (title, author, replies, last post) from saved forum HTML
  - `GET /` — Renders threads with inline Jinja2 template (HTML/CSS/JS embedded in Python)
  - `POST /update` — Clears in-memory thread cache to force re-parse
- **`html_files/board_515.html`** — User-provided: manually saved forum page (Ctrl+S from browser)
- **`requirements.txt`** — `flask==3.0.3`, `beautifulsoup4==4.12.3`

## Key Design Decisions

- **No database**: Threads parsed from static HTML file, cached in memory, reloaded on restart
- **Client-side blocking**: Blocked users stored in browser `localStorage` (key: `sudanese_blocked_users`), not server-side
- **CSS selectors are approximate**: The parser uses generic vBulletin-era selectors (`table tr, div.threadbit, li.thread, tr.thread`) that likely need adjustment after inspecting real forum HTML
- **Manual data refresh**: User must re-save the forum page from browser and restart the app
