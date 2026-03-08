"""
train.py — Train a small CNN on MNIST for PYNQ hardware deployment.

Architecture mirrors the RTL exactly:
  Conv(1→4, 3x3, no pad) → ReLU → MaxPool(2x2) → Flatten(676) → FC(676→10) → ReLU

Run: python train.py
Output: mnist_cnn.pth
"""

import torch
import torch.nn as nn
import torch.nn.functional as F
from torchvision import datasets, transforms
from torch.utils.data import DataLoader


class MnistCNN(nn.Module):
    """
    CNN that exactly matches the RTL pipeline:
      - Conv2d(1, 4, 3, padding=0, bias=True)  → output: 4×26×26
      - ReLU
      - MaxPool2d(2, 2)                         → output: 4×13×13
      - Flatten                                 → 676
      - Linear(676, 10, bias=True)
      - ReLU  ← MUST be here to match RTL FC ReLU output
    """

    def __init__(self):
        super().__init__()
        self.conv = nn.Conv2d(1, 4, kernel_size=3, padding=0, bias=True)
        self.pool = nn.MaxPool2d(2, 2)
        self.fc   = nn.Linear(676, 10, bias=True)

    def forward(self, x):
        x = F.relu(self.conv(x))  # (N, 4, 26, 26)
        x = self.pool(x)          # (N, 4, 13, 13)
        x = x.flatten(1)          # (N, 676)
        x = self.fc(x)            # (N, 10)  — raw logits for CrossEntropyLoss; RTL applies ReLU in hardware
        return x


def train(epochs=10, batch_size=64, lr=1e-3, save_path="mnist_cnn.pth"):
    transform = transforms.Compose([transforms.ToTensor()])

    train_set = datasets.MNIST("./data", train=True,  download=True, transform=transform)
    test_set  = datasets.MNIST("./data", train=False, download=True, transform=transform)

    train_loader = DataLoader(train_set, batch_size=batch_size, shuffle=True,  num_workers=2)
    test_loader  = DataLoader(test_set,  batch_size=1000,       shuffle=False, num_workers=2)

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    print(f"Training on: {device}")

    model     = MnistCNN().to(device)
    optimizer = torch.optim.Adam(model.parameters(), lr=lr)
    criterion = nn.CrossEntropyLoss()

    best_acc = 0.0
    for epoch in range(1, epochs + 1):
        # --- Training ---
        model.train()
        total_loss = 0.0
        for images, labels in train_loader:
            images, labels = images.to(device), labels.to(device)
            optimizer.zero_grad()
            loss = criterion(model(images), labels)
            loss.backward()
            optimizer.step()
            total_loss += loss.item()

        # --- Evaluation ---
        model.eval()
        correct = 0
        with torch.no_grad():
            for images, labels in test_loader:
                images, labels = images.to(device), labels.to(device)
                correct += (model(images).argmax(dim=1) == labels).sum().item()
        acc = correct / 10_000 * 100

        print(f"Epoch {epoch:2d}/{epochs}  loss={total_loss/len(train_loader):.4f}  acc={acc:.2f}%")

        if acc > best_acc:
            best_acc = acc
            torch.save(model.state_dict(), save_path)

    print(f"\nBest accuracy: {best_acc:.2f}%  — saved to {save_path}")
    if best_acc < 98.0:
        print("WARNING: accuracy below 98%. Consider training longer before weight export.")
    return best_acc


if __name__ == "__main__":
    train()
