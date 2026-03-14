@echo off
chcp 65001 >nul
echo [*] 欢迎使用 Restormer 图像去噪演示系统安装向导
echo [*] 提示: 运行过程中如遇网络卡顿或报错，可随时按 Ctrl+C 强行终止并退出。

:prompt_conda
set /p HAS_CONDA="[?] 请问您的系统是否已经安装了 Anaconda 或 Miniconda？(Y/N): "
if /I "%HAS_CONDA%"=="Y" goto check_conda
if /I "%HAS_CONDA%"=="N" goto install_guide
echo [!] 输入无效，请输入 Y 或 N。
goto prompt_conda

:install_guide
echo.
echo [*] 引导说明：本系统依赖 Conda 运行环境，由于您未安装，请按以下步骤操作：
echo [*] 1. 前往 Miniconda 官网下载安装程序：https://docs.conda.io/en/latest/miniconda.html
echo [*] 2. 运行安装程序时，请务必勾选 "Add Miniconda3 to my PATH environment variable"（将其加入环境变量）。
echo [*] 3. 安装完成后，关闭当前窗口，重新双击运行本 install.bat 脚本。
echo.
pause
exit /b

:check_conda
echo.
echo [*] 开始检测 Conda 环境...
call conda --version >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] 严重错误: 未检测到 Conda 命令，请检查环境变量。
    pause
    exit /b
)

echo [*] 检测通过！正在创建纯净的 Python 3.10 基础环境...
call conda create -n restormer_env python=3.10 -c https://repo.anaconda.com/pkgs/main --override-channels -y

echo [*] 正在激活环境并使用 Pip 极速安装核心依赖...
call conda activate restormer_env

echo [*] 1/2 正在从 PyTorch 官方源拉取带 CUDA 11.8 加速的深度学习框架...
pip install torch torchvision --index-url https://download.pytorch.org/whl/cu118

echo [*] 2/2 正在从阿里云源拉取 UI 与核心逻辑库...
pip install gradio==4.19.2 einops==0.7.0 Pillow torchinfo scikit-image torchmetrics "numpy<2.0.0" "huggingface_hub<0.26.0" -i https://mirrors.aliyun.com/pypi/simple/
echo.
echo [*] 环境构建彻底完成！
echo [*] 准备就绪，请直接双击 run.bat 启动系统。
pause