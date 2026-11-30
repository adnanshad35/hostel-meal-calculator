"""Builds the HostelMate user guide PDFs into website/guide/.

    python tool/build_guide.py

The text is in tool/guide/content.py and the screenshots in
tool/guide/shots/. Each language becomes an HTML page in build/guide/,
which Chrome prints to PDF. Run it after changing either, then commit the
PDFs; tool/build_site.py copies them with the rest of website/.
"""

import html
import os
import re
import shutil
import subprocess
import sys

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(__file__), 'guide'))
import content  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GUIDE = os.path.join(ROOT, 'tool', 'guide')
BUILD = os.path.join(ROOT, 'build', 'guide')
OUTPUT = os.path.join(ROOT, 'website', 'guide')
FONTS = os.path.join(ROOT, 'assets', 'fonts')
ICON = os.path.join(ROOT, 'website', 'icon.png')

CHROME_PATHS = [
    r'C:\Program Files\Google\Chrome\Application\chrome.exe',
    r'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe',
    r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
    '/usr/bin/google-chrome',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
]


def find_chrome():
    for path in CHROME_PATHS:
        if os.path.isfile(path):
            return path
    sys.exit('Chrome or Edge is needed to print the PDFs.')


def file_url(path):
    return 'file:///' + os.path.abspath(path).replace('\\', '/')


def rich(text):
    """Escapes text and turns {b:…}, {g:…} and {r:…} into coloured spans."""
    text = html.escape(text)
    return re.sub(r'\{([bgr]):([^}]*)\}', r'<span class="\1">\2</span>', text)


def prepare_shots():
    """Saves each screenshot as a JPEG, which keeps the PDFs small."""
    folder = os.path.join(BUILD, 'img')
    os.makedirs(folder, exist_ok=True)
    for name in os.listdir(os.path.join(GUIDE, 'shots')):
        if not name.endswith('.png'):
            continue
        image = Image.open(os.path.join(GUIDE, 'shots', name)).convert('RGB')
        image.save(os.path.join(folder, name[:-4] + '.jpg'), quality=84, optimize=True)
    shutil.copy(ICON, os.path.join(folder, 'icon.png'))


def phone(name, lang):
    return f'<img class="phone" src="img/{name}.jpg" alt="">'


def render(lang):
    t = content.TEXT[lang]
    tr = lambda value: value[lang]  # noqa: E731
    parts = []

    # Cover.
    parts.append(f'''
<section class="cover">
  <div class="cover-top">
    <img class="logo" src="img/icon.png" alt="">
    <div class="brand">HostelMate</div>
  </div>
  <h1>{rich(t['title'])}</h1>
  <p class="cover-sub">{rich(t['subtitle'])}</p>
  <div class="cover-phones">
    {phone('expenses', lang)}{phone('balance_top', lang)}{phone('meals', lang)}
  </div>
  <div class="cover-foot"><span>{rich(t['edition'].format(v=content.VERSION))}</span><span>{t['web']}</span></div>
</section>''')

    # Contents and where to start.
    titles = [tr(ch['title']) for ch in content.CHAPTERS] + [t['trouble']]
    items = ''.join(
        f'<li><span class="n">{i}</span><span>{rich(title)}</span></li>'
        for i, title in enumerate(titles, 1))
    paths = ''.join(
        f'<div class="path"><h4>{rich(who)}</h4><p>{rich(what)}</p></div>' for who, what in t['paths'])
    parts.append(f'''
<section class="page front">
  <h2 class="front-h">{t['contents']}</h2>
  <ol class="toc">{items}</ol>
  <h2 class="front-h">{t['start']}</h2>
  <div class="paths">{paths}</div>
  <p class="legend">{rich(t['legend'])}</p>
</section>''')

    # Chapters, one after another.
    for number, chapter in enumerate(content.CHAPTERS, 1):
        blocks = ''
        for block in chapter['blocks']:
            steps = ''.join(
                f'<li><h4>{rich(tr(title))}</h4><p>{rich(tr(text))}</p></li>'
                for title, text in block['steps'])
            admin = f'<span class="admin">{t["admins"]}</span>' if block.get('admin') else ''
            extra = ''
            example = content.EXAMPLES.get(block.get('example'))
            if example:
                lines = ''.join(
                    f'<tr><td>{rich(tr(a))}</td><td>{rich(tr(b))}</td></tr>' for a, b in example['rows'])
                extra += f'<div class="example"><div class="ex-h">{t["example"]} · {rich(tr(example["title"]))}</div><table>{lines}</table></div>'
            if block.get('tip'):
                extra += f'<div class="tip"><b>{t["tip"]}</b> {rich(tr(block["tip"]))}</div>'
            shots = ''.join(phone(name, lang) for name in block['shots'])
            extra = f'<div class="extras">{extra}</div>' if extra else ''
            blocks += f'''
<div class="block shots-{len(block['shots'])}">
  <div class="text">{admin}<ol class="steps">{steps}</ol></div>
  <div class="shots">{shots}</div>
  {extra}
</div>'''
        parts.append(f'''
<section class="chapter">
  <header class="ch-head">
    <div class="ch-num"><small>{t['chapter']}</small>{number}</div>
    <div><h2>{rich(tr(chapter['title']))}</h2><p>{rich(tr(chapter['intro']))}</p></div>
  </header>
  {blocks}
</section>''')

    # Problems and fixes.
    groups = ''
    for name, items in content.TROUBLE:
        cards = ''.join(
            f'<div class="q"><h4>{rich(tr(q))}</h4><p>{rich(tr(a))}</p></div>' for q, a in items)
        groups += f'<h3 class="tg">{rich(tr(name))}</h3><div class="qs">{cards}</div>'
    parts.append(f'''
<section class="page trouble">
  <header class="ch-head">
    <div class="ch-num"><small>{t['chapter']}</small>{len(content.CHAPTERS) + 1}</div>
    <div><h2>{rich(t['trouble'])}</h2><p>{rich(t['trouble_lead'])}</p></div>
  </header>
  {groups}
  <div class="help">
    <h3>{rich(t['help_title'])}</h3>
    <p>{rich(t['help_text'])}</p>
  </div>
</section>''')

    with open(os.path.join(GUIDE, 'guide.css'), encoding='utf-8') as f:
        css = f.read().replace('{{FONTS}}', file_url(FONTS))

    page = f'''<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<title>{html.escape(t['title'])}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Hind+Siliguri:wght@400;500;600;700&display=block" rel="stylesheet">
<style>{css}</style>
</head>
<body class="lang-{lang}">
{''.join(parts)}
</body>
</html>'''
    path = os.path.join(BUILD, f'guide-{lang}.html')
    with open(path, 'w', encoding='utf-8') as f:
        f.write(page)
    return path


def print_pdf(chrome, source, target):
    if os.path.exists(target):
        os.remove(target)
    subprocess.run([
        chrome, '--headless=new', '--disable-gpu', '--no-pdf-header-footer',
        '--allow-file-access-from-files', '--virtual-time-budget=20000',
        f'--print-to-pdf={target}', file_url(source),
    ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if not os.path.isfile(target):
        sys.exit('Chrome did not write ' + target)
    print(f'{os.path.relpath(target, ROOT)}  {os.path.getsize(target) / 1e6:.1f} MB')


def main():
    chrome = find_chrome()
    if os.path.isdir(BUILD):
        shutil.rmtree(BUILD)
    os.makedirs(OUTPUT, exist_ok=True)
    prepare_shots()
    for lang in ('en', 'bn'):
        source = render(lang)
        print_pdf(chrome, source, os.path.join(OUTPUT, content.TEXT[lang]['file']))


if __name__ == '__main__':
    main()
