# 图像去噪演示系统交付文档

### 一、 交付说明

本项目包含用于开题报告的自研 CNN-Transformer 混合模型，以及目前业内开源的 SOTA 图像恢复模型 Restormer。文档及系统内部的图片展示，主要基于开源 Restormer 模型在真实场景下的去噪效果。具体各模块及脚本文件的对应关系，详见下文“文件结构”小节。
<img src="./文档图片/项目开头.png" alt="项目头" style="zoom:100%;" />

---

### 二、 快速上手

本项目针对 Windows 环境提供了极简的自动部署脚本，客户无需配置复杂的 Linux 穿透容器。

1. **环境准备**： 在 Windows 系统中下载并安装 [Anaconda 或 Miniconda](https://docs.conda.io/en/latest/miniconda.html)。**注意：在安装向导中，请务必勾选“Add Anaconda/Miniconda to my PATH environment variable”选项。**
2. **一键构建**： 双击项目根目录下的 `install.bat` 脚本，按终端提示输入 `Y`。系统将自动创建隔离环境并拉取所需的所有底层依赖（包括 PyTorch 与 Gradio）。
3. **启动系统**： 构建完成后，双击运行 `run.bat`。
4. **访问界面**： 等待终端输出 Local URL 后，在浏览器地址栏输入 `http://127.0.0.1:7860` 即可进入交互式去噪 UI 界面。

------

### 三、 文件结构

Plaintext

```
.
|-- README.md                             # 项目说明文档与快速上手指南
|-- app_Restormer.py                      # (主入口) Restormer 模型的 Gradio UI 推理管线
|-- app_CNNTransformer.py                 # (备用入口) 自研 CNN-Transformer 模型的 UI 推理管线
|-- Restormer.py                          # Restormer 官方网络架构桥接文件
|-- restormer_arch.py                     # Restormer 官方网络层级定义核心源码
|-- model.py                              # 自研 CNN-Transformer 网络架构定义文件
|-- train.py                              # 自研模型的本地训练与感知损失验证脚本
|
|-- data/                                 # 训练数据集存放目录
|   |-- BSDS500-master/                   # BSDS500 图像分割与去噪基准数据集
|   `-- BSDS500-master.zip
|
|-- weights/                              # 预训练权重存放目录
|   |-- gaussian_color_denoising_blind.pth# Restormer 官方高斯盲去噪预训练权重 (极佳)
|   |-- real_denoising.pth                # Restormer 官方真实感光度噪声预训练权重
|   `-- hybrid_denoise_best.pth           # 自研 CNN-Transformer 本地训练得到的最优权重
|
|-- install.bat                           # Windows 环境一键安装与依赖构建脚本
|-- run.bat                               # Windows 演示系统一键拉起脚本
|-- environment.yml                       # Conda 环境依赖列表备份
|-- requirements.txt                      # pip 库依赖列表备份
|-- loss_curve.png                        # 自研模型训练的 Loss 收敛曲线图
|
`-- 文档图片/                              # README 及说明书依赖的静态资源
    `-- Snipaste_2026-03-10_23-04-43.png
```



### 四、 ASCII 算法图解

#### 1. 自研 CNN-Transformer 混合去噪网络
本图解以默认测试张量大小 `[Batch=1, Channels=3, Height=256, Width=256]` 为例，追踪网络前向传播过程中的维度变化：

```text
========================================================================================
[Input] 含噪 YCbCr 图像 ────────► Shape: (1, 3, 256, 256)
========================================================================================
            │
            ├──► Slice [:, 0:1, :, :] ──► Y 亮度分支        ► (1, 1, 256, 256)
            │
            └──► Slice [:, 1:3, :, :] ──► CbCr 色度分支     ► (1, 2, 256, 256)

【亮度分支 (Y Branch): 全局 Transformer】
  (1, 1, 256, 256)
         │
  [Patch Embedding (Conv2d, k=4, s=4)]──► (1, 64, 64, 64)    # d_model=64, 降采样
         │
  [Flatten & Transpose]               ──► (1, 4096, 64)      # Seq_len=4096 (64x64)
         │
  [Transformer Encoder (nhead=4)]     ──► (1, 4096, 64)      # 全局自注意力计算
         │
  [Transpose & Reshape]               ──► (1, 64, 64, 64)    # 恢复空间维度
         │
  [Patch Un-embedding (ConvTranspose)]──► (1, 1, 256, 256)   # 上采样恢复原图分辨率
         │
         + ◄── [残差连接: + Input Y]
         │
    Y_denoised                        ──► (1, 1, 256, 256)

【色度分支 (CbCr Branch): 轻量级 CNN】
  (1, 2, 256, 256)
         │
  [Conv2d (3x3) -> ReLU]              ──► (1, 16, 256, 256)  # 局部特征提取
         │
  [Conv2d (3x3) -> ReLU]              ──► (1, 16, 256, 256)
         │
  [Conv2d (3x3)]                      ──► (1, 2, 256, 256)   # 映射回双通道
         │
         + ◄── [残差连接: + Input CbCr]
         │
   CbCr_denoised                      ──► (1, 2, 256, 256)

【跨通道注意力特征融合 (Fusion Module)】
  [Concat(Y_denoised, CbCr_denoised)] ──► merged             ► (1, 3, 256, 256)
         │
         ├──► [1x1 Conv -> ReLU -> 1x1 Conv -> Sigmoid]      ► Attention Weights (1, 3, 256, 256)
         │
         └──► (merged ⊙ Attention Weights) + merged
                │
========================================================================================
[Output] 去噪后 YCbCr 图像 ──────► Shape: (1, 3, 256, 256)
========================================================================================
```

#### 2. 开源 Restormer 架构

基于 Multi-Dconv Head Transposed Attention (MDTA) 与 Gated-Dconv Feed-Forward Network (GDFN) 构建的 SOTA 恢复模型。

Plaintext

```
========================================================================================
[Input Image] ────────► Shape: (B, 3, H, W)
========================================================================================
       │
[3x3 Conv] ───────────► 浅层特征提取
       │
       ├──► [Encoder Level 1~4] (包含 MDTA 与 GDFN 模块，逐步下采样提取深层语义)
       │
       ├──► [Bottleneck] (最深层特征处理)
       │
       ├──► [Decoder Level 1~4] (逐步上采样，并与 Encoder 进行 Skip Connection 特征拼接)
       │
[3x3 Conv] ───────────► 映射回 RGB 通道
       │
       + ◄── [全局残差连接: + Input Image]
       │
========================================================================================
[Output Image] ───────► Shape: (B, 3, H, W)
========================================================================================
```

------

### 五、 结果展示

以下为 Restormer 模型在处理高斯劣化噪声时的实际效果对比：

![结果展示](./文档图片/结果展示.png)

*(注：左侧或上侧为加噪输入图，右侧或下侧为网络推理去噪输出图)
