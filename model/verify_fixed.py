"""
verify_fixed.py — Validate Q16.16 fixed-point inference accuracy on MNIST.

This script simulates the exact integer arithmetic that the RTL will use,
verifying that quantization does not reduce accuracy below 97%.

Must be run after export_weights.py (needs mnist_cnn.pth and .svh weight files).

Run:
  python verify_fixed.py [--samples N]

Default: N=500 (fast). Use N=10000 for full test set validation.
"""

import os
import sys
import argparse
import numpy as np
import torch
from torchvision import datasets, transforms

sys.path.insert(0, os.path.dirname(__file__))
from train import MnistCNN

SCALE     = 65536
INT32_MAX =  2_147_483_647
INT32_MIN = -2_147_483_648


# ---------------------------------------------------------------------------
# Q16.16 arithmetic primitives — match RTL exactly
# ---------------------------------------------------------------------------

def q16_mul(a: int, b: int) -> int:
    """
    Q16.16 multiply: (a * b) >> 16, saturated to 32-bit signed.
    In RTL: full[47:16] of a 64-bit signed product.
    """
    result = (int(a) * int(b)) >> 16
    return int(np.clip(result, INT32_MIN, INT32_MAX))


def q16_add(a: int, b: int) -> int:
    """Q16.16 addition with 32-bit signed saturation."""
    return int(np.clip(int(a) + int(b), INT32_MIN, INT32_MAX))


def q16_relu(x: int) -> int:
    """ReLU: clamp negative values to zero."""
    return max(0, x)


def to_q16(val: float) -> int:
    return int(np.clip(round(float(val) * SCALE), INT32_MIN, INT32_MAX))


# ---------------------------------------------------------------------------
# Layer-wise fixed-point inference
# ---------------------------------------------------------------------------

def conv_fixed(image_q16: np.ndarray,
               weights_q16: np.ndarray,
               bias_q16: np.ndarray) -> np.ndarray:
    """
    2D convolution with 4 filters, 3x3 kernels, no padding, followed by ReLU.
    image_q16:   (28, 28) int32
    weights_q16: (4, 3, 3) int32
    bias_q16:    (4,) int32
    Returns:     (4, 26, 26) int32
    """
    output = np.zeros((4, 26, 26), dtype=np.int64)
    for f in range(4):
        for r in range(26):
            for c in range(26):
                acc = int(bias_q16[f])
                for kr in range(3):
                    for kc in range(3):
                        acc = q16_add(acc, q16_mul(
                            int(image_q16[r + kr, c + kc]),
                            int(weights_q16[f, kr, kc])
                        ))
                output[f, r, c] = q16_relu(acc)
    return output.astype(np.int32)


def maxpool_fixed(feat_q16: np.ndarray) -> np.ndarray:
    """
    2x2 max pooling with stride 2.
    feat_q16: (4, 26, 26) int32
    Returns:  (4, 13, 13) int32
    """
    output = np.zeros((4, 13, 13), dtype=np.int32)
    for f in range(4):
        for r in range(13):
            for c in range(13):
                window = feat_q16[f, r*2:r*2+2, c*2:c*2+2]
                output[f, r, c] = int(window.max())
    return output


def fc_fixed(vec_q16: np.ndarray,
             weights_q16: np.ndarray,
             bias_q16: np.ndarray) -> np.ndarray:
    """
    Fully connected layer: 676 inputs → 10 outputs, with ReLU.
    vec_q16:     (676,) int32
    weights_q16: (10, 676) int32
    bias_q16:    (10,) int32
    Returns:     (10,) int32
    """
    output = np.zeros(10, dtype=np.int32)
    for n in range(10):
        acc = int(bias_q16[n])
        for i in range(676):
            acc = q16_add(acc, q16_mul(int(vec_q16[i]), int(weights_q16[n, i])))
        output[n] = q16_relu(acc)
    return output


def infer_fixed(image_np: np.ndarray,
                conv_w: np.ndarray, conv_b: np.ndarray,
                fc_w: np.ndarray,   fc_b: np.ndarray) -> int:
    """
    Run full fixed-point inference pipeline on a single 28x28 image.
    image_np: (28, 28) float32, range [0, 1]
    Returns:  predicted digit (0-9)
    """
    # Convert image pixels to Q16.16
    image_q16 = np.array([[to_q16(v) for v in row] for row in image_np], dtype=np.int32)

    feat = conv_fixed(image_q16, conv_w, conv_b)    # (4, 26, 26)
    pool = maxpool_fixed(feat)                       # (4, 13, 13)
    vec  = pool.flatten()                            # (676,)
    out  = fc_fixed(vec, fc_w, fc_b)                # (10,)

    return int(np.argmax(out))


# ---------------------------------------------------------------------------
# Load weights from trained model
# ---------------------------------------------------------------------------

def load_weights_q16(model: MnistCNN):
    """Extract weights from PyTorch model and convert to Q16.16 int32 arrays."""
    conv_w_f = model.conv.weight.data.numpy()  # (4, 1, 3, 3)
    conv_b_f = model.conv.bias.data.numpy()    # (4,)
    fc_w_f   = model.fc.weight.data.numpy()   # (10, 676)
    fc_b_f   = model.fc.bias.data.numpy()     # (10,)

    conv_w = np.array([[[[to_q16(model.conv.weight.data[f,0,r,c])
                          for c in range(3)] for r in range(3)] for _ in range(1)]
                        for f in range(4)], dtype=np.int32).squeeze(1)  # (4,3,3)

    conv_b = np.array([to_q16(v) for v in conv_b_f], dtype=np.int32)
    fc_w   = np.array([[to_q16(v) for v in row] for row in fc_w_f], dtype=np.int32)
    fc_b   = np.array([to_q16(v) for v in fc_b_f], dtype=np.int32)

    return conv_w, conv_b, fc_w, fc_b


# ---------------------------------------------------------------------------
# Main validation loop
# ---------------------------------------------------------------------------

def validate(n_samples: int = 500) -> float:
    model_path = os.path.join(os.path.dirname(__file__), "mnist_cnn.pth")
    if not os.path.exists(model_path):
        print(f"ERROR: {model_path} not found. Run train.py first.")
        sys.exit(1)

    model = MnistCNN()
    model.load_state_dict(torch.load(model_path, map_location="cpu"))
    model.eval()

    print("Extracting Q16.16 weights...")
    conv_w, conv_b, fc_w, fc_b = load_weights_q16(model)

    transform = transforms.Compose([transforms.ToTensor()])
    test_set = datasets.MNIST("./data", train=False, download=True, transform=transform)

    n_samples = min(n_samples, len(test_set))
    correct = 0

    print(f"Running fixed-point inference on {n_samples} samples...")
    for i in range(n_samples):
        image, label = test_set[i]
        image_np = image.squeeze().numpy()  # (28, 28) float32

        pred = infer_fixed(image_np, conv_w, conv_b, fc_w, fc_b)
        if pred == label:
            correct += 1

        if (i + 1) % 50 == 0:
            running_acc = correct / (i + 1) * 100
            print(f"  [{i+1:4d}/{n_samples}]  running accuracy: {running_acc:.2f}%")

    accuracy = correct / n_samples * 100
    print(f"\nQ16.16 fixed-point accuracy: {accuracy:.2f}% ({correct}/{n_samples})")

    if accuracy < 97.0:
        print("FAIL: accuracy below 97% threshold. Check weight export or retrain.")
        return accuracy

    print("PASS: accuracy >= 97%. Safe to proceed with RTL implementation.")
    return accuracy


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Validate Q16.16 CNN accuracy")
    parser.add_argument("--samples", type=int, default=500,
                        help="Number of test images to evaluate (default: 500)")
    args = parser.parse_args()
    validate(args.samples)
