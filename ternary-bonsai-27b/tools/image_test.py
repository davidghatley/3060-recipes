"""Image input check through the vision projector (serve.sh with TB_MMPROJ=1).

Draws a 448x448 PNG with the standard library (white background, a red filled circle on the left, a blue filled
square on the right, a green horizontal bar along the bottom), sends it as a data URI to /v1/chat/completions and
checks that the answer names the three shapes and colours. Thinking off, temperature 0, capped output.
    python3 -I tools/image_test.py --label NAME [--url http://127.0.0.1:8108]
Appends one line to runs/ledger.jsonl and saves the image to runs/image-test.png.
"""
import argparse, base64, json, os, struct, time, urllib.request, zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def png(w, h, px):
    raw = b"".join(b"\x00" + bytes(px[y * w * 3:(y + 1) * w * 3]) for y in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def image():
    w = h = 448
    px = bytearray([255] * (w * h * 3))
    def put(x, y, c):
        i = (y * w + x) * 3; px[i:i + 3] = bytes(c)
    for y in range(h):
        for x in range(w):
            if (x - 112) ** 2 + (y - 180) ** 2 < 80 ** 2: put(x, y, (220, 20, 20))
            elif 260 <= x < 400 and 110 <= y < 250: put(x, y, (20, 40, 220))
            elif 40 <= x < 408 and 340 <= y < 380: put(x, y, (20, 170, 40))
    return png(w, h, px)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:" + os.environ.get("PORT", "8108"))
    ap.add_argument("--label", required=True)
    a = ap.parse_args()
    data = image()
    open(os.path.join(ROOT, "runs", "image-test.png"), "wb").write(data)
    uri = "data:image/png;base64," + base64.b64encode(data).decode()
    body = {"messages": [{"role": "user", "content": [
        {"type": "image_url", "image_url": {"url": uri}},
        {"type": "text", "text": "Describe this image: list every shape you see with its colour and its position (left, right, top, bottom). One line per shape."}]}],
        "max_tokens": 300, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}
    t0 = time.time()
    req = urllib.request.Request(a.url + "/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    d = json.load(urllib.request.urlopen(req, timeout=600))
    ans = d["choices"][0]["message"].get("content") or ""
    low = ans.lower()
    checks = {"red circle": "red" in low and "circle" in low, "blue square": "blue" in low and ("square" in low or "rectangle" in low),
              "green bar": "green" in low and any(k in low for k in ("bar", "rectangle", "line", "stripe"))}
    t = d.get("timings", {})
    rec = {"label": a.label, "run": time.strftime("%Y%m%d-%H%M%S"), "case": "image", "t": round(time.time(), 1),
           "found": f"{sum(checks.values())}/3", "checks": checks, "prompt_n": t.get("prompt_n"),
           "prefill_tps": round(t.get("prompt_per_second", 0), 1), "decode_tps": round(t.get("predicted_per_second", 0), 2),
           "wall_s": round(time.time() - t0, 2), "answer": ans.strip()[:400]}
    open(os.path.join(ROOT, "runs", "ledger.jsonl"), "a").write(json.dumps(rec) + "\n")
    print(json.dumps(rec, indent=1))


main()
