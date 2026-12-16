#!/usr/bin/env python3
#
# DFT
# https://berkeley.edu
#

import os, sys
import struct
import matplotlib.pyplot as plt
import numpy as np

def DFT(x):
    """
    Function to calculate the 
    discrete Fourier Transform 
    of a 1D real-valued signal x
    """
    N = len(x)
    n = np.arange(N)
    k = n.reshape((N, 1))
    e = np.exp(-2j * np.pi * k * n / N)
    
    X = np.dot(e, x)
    
    return X

def plotDFT(x, y, Ref_y):
    x = np.asarray(x, dtype=np.float64)
    y = np.asarray(y, dtype=np.float64)
    Ref_y = np.asarray(Ref_y, dtype=np.float64)

    # RTL과 Reference 데이터 일치 여부 검증
    diff = np.abs(y - Ref_y)
    mismatch_cnt = np.count_nonzero(diff > 0)
    print(f"[Python Check] Mismatched samples: {mismatch_cnt} / {len(y)}, Max diff: {np.max(diff)}")
    if mismatch_cnt > 0:
        bad_idx = np.where(diff > 0)[0][:10]
        for idx in bad_idx:
            print(f"  idx={idx}: x={x[idx]}, RTL_y={y[idx]}, Ref_y={Ref_y[idx]}")

    # Calculate DFT
    Xi = DFT(x)
    X = (Xi.real * Xi.real) + (Xi.imag * Xi.imag)
    
    Yi = DFT(y)
    Y = (Yi.real * Yi.real) + (Yi.imag * Yi.imag)
    
    Ref_Yi = DFT(Ref_y)
    Ref_Y = (Ref_Yi.real * Ref_Yi.real) + (Ref_Yi.imag * Ref_Yi.imag)

    # Calculate the frequency
    N = len(X)
    freq = np.arange(N) * (F_SAMPLE / float(N))
    
    # Get the one side frequency
    n_oneside = N // 2
    f_oneside = freq[:n_oneside]
    
    # Normalize the amplitude (log10(0) 방지)
    X_oneside = np.log10(np.maximum(X[:n_oneside] / n_oneside, 1e-12))
    Y_oneside = np.log10(np.maximum(Y[:n_oneside] / n_oneside, 1e-12))
    Ref_Y_oneside = np.log10(np.maximum(Ref_Y[:n_oneside] / n_oneside, 1e-12))

    print(f"[DFT Check] Max spectrum diff: {np.max(np.abs(Y_oneside - Ref_Y_oneside))}")

    # 두 출력 스펙트럼의 Y축 스케일 통일
    y_min = min(np.min(Y_oneside), np.min(Ref_Y_oneside)) - 0.5
    y_max = max(np.max(Y_oneside), np.max(Ref_Y_oneside)) + 0.5
    
    plt.figure(figsize=(12, 8))
    
    # Plot Input
    plt.subplot(3, 2, 1)
    plt.plot(np.arange(0, N, 1), x)
    plt.title('Test Input x(t)')
    plt.xlabel('Time')
    plt.ylabel('Amplitude')
    
    # Plot Input Spectrum
    plt.subplot(3, 2, 2)
    plt.plot(f_oneside, X_oneside)
    plt.title('Test Input X(f)')
    plt.xlabel('Freq (Hz)')
    plt.ylabel('DFT Amplitude log10(|X(f)|)')
    
    # Plot Output
    plt.subplot(3, 2, 3)
    plt.plot(np.arange(0, N, 1), y)
    plt.title('RTL Output y(t)')
    plt.xlabel('Time')
    plt.ylabel('Amplitude')
    
    # Plot Output Spectrum
    plt.subplot(3, 2, 4)
    plt.plot(f_oneside, Y_oneside)
    plt.ylim(y_min, y_max)
    plt.title('RTL Output Y(f)')
    plt.xlabel('Freq (Hz)')
    plt.ylabel('DFT Amplitude log10(|Y(f)|)')
    
    # Plot Reference Output
    plt.subplot(3, 2, 5)
    plt.plot(np.arange(0, N, 1), Ref_y)
    plt.title('Ref. Output y(t)')
    plt.xlabel('Time')
    plt.ylabel('Amplitude')
    
    # Plot Reference Output Spectrum
    plt.subplot(3, 2, 6)
    plt.plot(f_oneside, Ref_Y_oneside)
    plt.ylim(y_min, y_max)
    plt.title('Ref. Output Y(f)')
    plt.xlabel('Freq (Hz)')
    plt.ylabel('DFT Amplitude log10(|Y(f)|)')

    plt.tight_layout()
    plt.show()

def read_exact(fp, size):
    buf = bytearray()
    while len(buf) < size:
        chunk = fp.read(size - len(buf))
        if not chunk:
            return None
        buf.extend(chunk)
    return bytes(buf)

#
# Start here -------------------------------------------
#
F_SAMPLE = 4800
x = []
y = []
Ref_y = []

if not os.path.exists("./fir8_fifo"):
    os.mkfifo("./fir8_fifo")

with open("./fir8_fifo", "rb") as fp_fifo:
    for i in range(0, F_SAMPLE):
        pkt = read_exact(fp_fifo, 6)
        if pkt is None:
            print(f"[Warning] FIFO closed early at sample {i}/{F_SAMPLE}")
            break
        vx, vy, vref = struct.unpack("<HHH", pkt)
        x.append(vx)
        y.append(vy)
        Ref_y.append(vref)

print(f"Total samples received: {len(x)}")
if len(x) > 0:
    plotDFT(x, y, Ref_y)
