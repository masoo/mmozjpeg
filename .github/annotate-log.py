# Temporary: show the end of a log as annotations, which can be read without signing in.
import sys

text = open(sys.argv[1], errors="replace").read()
start = text.find("Failures:")
text = text[start:] if start >= 0 else text[-24000:]
text = "".join(c if c == "\n" or 32 <= ord(c) < 127 else "?" for c in text)
for i in range(0, min(len(text), 27000), 3000):
    chunk = text[i:i + 3000].replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    print(f"::error title=log {i // 3000}::{chunk}")
