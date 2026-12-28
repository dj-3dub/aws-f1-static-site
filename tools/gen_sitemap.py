#!/usr/bin/env python3
import argparse, os, time
from urllib.parse import quote

XML_HEADER = '<?xml version="1.0" encoding="UTF-8"?>\n'
TPL_START = '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
TPL_END = '</urlset>\n'

def build_sitemap(base_url:str, root:str)->str:
    lines = [XML_HEADER, TPL_START]
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        for fn in sorted(filenames):
            if fn.startswith('.') or fn == "404.html":
                continue
            if not any(fn.lower().endswith(ext) for ext in (".html",".htm")):
                continue
            rel = os.path.relpath(os.path.join(dirpath, fn), root).replace(os.sep, "/")
            if fn == "index.html":
                rel = rel[:-len(fn)]  # list the directory URL, not index.html
            url = f"{base_url.rstrip('/')}/{quote(rel)}"
            mtime = int(os.path.getmtime(os.path.join(dirpath, fn)))
            lastmod = time.strftime("%Y-%m-%d", time.gmtime(mtime))
            lines.append("  <url>\n")
            lines.append(f"    <loc>{url}</loc>\n")
            lines.append(f"    <lastmod>{lastmod}</lastmod>\n")
            lines.append("    <changefreq>weekly</changefreq>\n")
            lines.append("    <priority>0.5</priority>\n")
            lines.append("  </url>\n")
    lines.append(TPL_END)
    return "".join(lines)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--site-url", required=True, help="Canonical site URL, e.g. https://f1.pizza")
    ap.add_argument("--root", default="website", help="Path to the website root")
    ap.add_argument("--out", default="website/sitemap.xml", help="Output file path")
    args = ap.parse_args()

    xml = build_sitemap(args.site_url, args.root)
    os.makedirs(os.path.dirname(args.out) or ".", exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as f:
        f.write(xml)

    robots_path = os.path.join(args.root, "robots.txt")
    robots = f"User-agent: *\nAllow: /\nSitemap: {args.site_url.rstrip('/')}/sitemap.xml\n"
    with open(robots_path, "w", encoding="utf-8") as f:
        f.write(robots)

    print(f"Wrote {args.out} and {robots_path}")

if __name__ == "__main__":
    main()
