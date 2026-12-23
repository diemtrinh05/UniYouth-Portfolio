"""Measure warm rejection and admission limits with generated non-biometric images."""

from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import json
from math import ceil
from time import perf_counter

from PIL import Image, ImageDraw
from smoke_face import image_payload, post


def probe(size):
    image = Image.new("RGB", (size, size), "white")
    draw = ImageDraw.Draw(image)
    step = max(8, size // 16)
    for y in range(0, size, step):
        for x in range(0, size, step):
            if (x // step + y // step) % 2:
                draw.rectangle((x, y, x + step - 1, y + step - 1), fill="black")
    return {"userId": 1, "probe": {"imageBase64": image_payload(image, "JPEG"), "mimeType": "image/jpeg"}}


def measure(body, size, workers):
    def sample(_):
        start = perf_counter()
        response = post("enroll", body)
        return (perf_counter() - start) * 1000, response.get("status"), response.get("errorCode")

    with ThreadPoolExecutor(max_workers=workers) as pool:
        results = list(pool.map(sample, range(8)))
    distribution = Counter(f"{status}/{code}" for _, status, code in results)
    reject = sorted(elapsed for elapsed, status, _ in results if status == "NoFaceDetected")
    if not all(status == "NoFaceDetected" or (status == "TechnicalError" and code == "FACE_TIMEOUT")
               for _, status, code in results):
        raise RuntimeError("Unexpected status for a non-biometric fixture")
    print(json.dumps({"size": size, "workers": workers, "outcomes": distribution,
                      "no_face_p50_ms": round(reject[ceil(len(reject)*.5)-1], 2) if reject else None,
                      "no_face_p95_ms": round(reject[ceil(len(reject)*.95)-1], 2) if reject else None}), flush=True)


if __name__ == "__main__":
    for dimension in (256, 640):
        body = probe(dimension)
        assert post("enroll", body)["status"] == "NoFaceDetected"
        for concurrency in (1, 2, 4):
            measure(body, dimension, concurrency)
