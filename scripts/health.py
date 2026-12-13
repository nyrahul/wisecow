"""Check the final HTTP status after redirects."""
import argparse
import http.client
import ssl
import urllib.request

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("url")
parser.add_argument("--timeout", type=float, default=5)
parser.add_argument("--ca", help="Trusted PEM certificate for a demo server")
args = parser.parse_args()
if not args.url.startswith(("http://", "https://")) or args.timeout <= 0:
    parser.error("Provide an HTTP(S) URL and a positive timeout")

try:
    context = ssl.create_default_context(cafile=args.ca)
    with urllib.request.urlopen(args.url, timeout=args.timeout, context=context) as response:
        healthy = 200 <= response.status < 300
        print("UP" if healthy else "DOWN", args.url, response.status)
        raise SystemExit(0 if healthy else 1)
except (OSError, ValueError, http.client.HTTPException) as error:
    print("DOWN", args.url, error)
    raise SystemExit(1)
