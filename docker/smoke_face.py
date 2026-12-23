"""Exercise Face Service's validation with generated, non-biometric images."""

from base64 import b64encode
from io import BytesIO
import json
from struct import pack
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from PIL import Image, ImageDraw


def post(path, data, expected_status=200):
    request = Request(
        "http://127.0.0.1:8001/internal/face/" + path,
        data=json.dumps(data).encode(),
        headers={"Content-Type": "application/json"},
    )
    try:
        response = urlopen(request, timeout=60)
    except HTTPError as error:
        response = error
    with response:
        assert response.code == expected_status, (path, response.code)
        return json.load(response)


def image_payload(image, format):
    buffer = BytesIO()
    image.save(buffer, format=format)
    return b64encode(buffer.getvalue()).decode()


def main():
    with urlopen("http://127.0.0.1:8001/health/ready", timeout=10) as response:
        assert response.status == 200

    image = Image.new("RGB", (256, 256), "white")
    drawing = ImageDraw.Draw(image)
    for y in range(0, 256, 16):
        for x in range(0, 256, 16):
            if (x // 16 + y // 16) % 2:
                drawing.rectangle((x, y, x + 15, y + 15), fill="black")

    probe = {"imageBase64": image_payload(image, "JPEG"), "mimeType": "image/jpeg"}
    assert post("enroll", {"userId": 1, "probe": probe})["status"] == "NoFaceDetected"
    for invalid_image in ("!base64!", image_payload(image, "PNG")):
        invalid = dict(probe, imageBase64=invalid_image)
        assert post("enroll", {"userId": 1, "probe": invalid})["status"] == "InvalidPayload"

    large_image = Image.new("RGB", (4096, 3073), "white")
    oversize = dict(probe, imageBase64=image_payload(large_image, "JPEG"))
    assert post("enroll", {"userId": 1, "probe": oversize})["status"] == "InvalidPayload"

    secret_marker = "synthetic-input-marker"
    validation = post("enroll", {"probe": {"imageBase64": secret_marker}}, 422)
    assert secret_marker not in json.dumps(validation)

    verify = {
        "userId": 1,
        "probe": probe,
        "attendanceContext": {"eventId": 1, "enableFaceVerification": True},
        "reference": {
            "faceProfileId": 1, "algorithm": "ArcFace",
            "embeddingBase64": b64encode(pack("<512f", *([float("nan")] * 512))).decode(),
        },
    }
    assert post("verify", verify)["status"] == "InvalidPayload"

    burst = {
        "userId": 1,
        "attendanceContext": {"eventId": 1, "enableFaceVerification": True, "enableLiveness": True},
        "capture": {"mode": "passive_auto_burst", "frameCount": 3, "mimeType": "image/jpeg"},
        "probe": {"frames": [
            {"frameIndex": i, "imageBase64": probe["imageBase64"], "capturedAtMs": 400 * i}
            for i in range(3)
        ]},
    }
    result = post("liveness/check", burst)
    assert result["status"] == "NoFaceDetected" and result["passed"] is not True
    print("PASS readiness, no-face enroll and liveness, malformed Base64, MIME mismatch, pixel limit, safe 422 and non-finite embedding")


if __name__ == "__main__":
    main()
