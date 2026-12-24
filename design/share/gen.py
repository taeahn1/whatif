import base64, json, sys, urllib.request, pathlib
key = pathlib.Path(r"C:\Users\taeah\OneDrive\Desktop\gemini_api_key.txt").read_text().strip().split("=", 1)[1]
out, prompt = sys.argv[1], sys.argv[2]
body = {"contents":[{"parts":[{"text":prompt}]}],
 "generationConfig":{"responseModalities":["IMAGE"],"imageConfig":{"aspectRatio":"9:16","imageSize":"2K"}}}
req = urllib.request.Request("https://generativelanguage.googleapis.com/v1beta/models/gemini-3-pro-image:generateContent",
 data=json.dumps(body).encode(), headers={"Content-Type":"application/json","x-goog-api-key":key})
r = json.load(urllib.request.urlopen(req, timeout=300))
for p in r["candidates"][0]["content"]["parts"]:
    d = p.get("inlineData") or p.get("inline_data")
    if d: open(out,"wb").write(base64.b64decode(d["data"])); print("ok", out); break
