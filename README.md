# DGX Qwen3.5-35B-A3B 128k 部署指南

在 NVIDIA DGX GB10 上部署 Qwen3.5-35B-A3B GGUF 模型，支持 128k 上下文 + Function Calling。

## 🎯 特性

- ✅ **128k 上下文**：完整 131,072 tokens 支持
- ✅ **Function Calling**：`--jinja` 支持工具调用
- ✅ **本地 Embedding**：bge-m3 GGUF
- ✅ **低显存占用**：~25GB（主模型 23GB + Embedding 1.6GB）
- ✅ **OpenAI 兼容 API**：直接对接各种框架

## 📊 硬件要求

| 配置 | 最低 | 推荐 |
|------|------|------|
| GPU | 24GB VRAM | 32GB+ VRAM |
| 内存 | 32GB | 64GB |
| 存储 | 50GB | 100GB |

测试环境：NVIDIA DGX GB10 (128GB VRAM)

## 🚀 快速开始

### 1. 下载模型

```bash
# 主模型 (~20GB)
HF_ENDPOINT=https://hf-mirror.com python3 -c "
from huggingface_hub import snapshot_download
snapshot_download(
    repo_id='Qwen/Qwen3.5-35B-A3B-GGUF',
    allow_patterns=['*Q4_K_M*'],
    local_dir='models/Qwen3.5-35B-A3B-GGUF'
)
"

# Embedding 模型 (~1.2GB)
HF_ENDPOINT=https://hf-mirror.com python3 -c "
from huggingface_hub import hf_hub_download
hf_hub_download(
    repo_id='CompendiumLabs/bge-m3-gguf',
    filename='bge-m3-f16.gguf',
    local_dir='models/bge-m3-gguf'
)
"
```

### 2. 编译 llama.cpp

推荐使用 [ik_llama.cpp](https://github.com/ikawrakow/ik_llama.cpp)（性能更好）：

```bash
git clone https://github.com/ikawrakow/ik_llama.cpp
cd ik_llama.cpp
cmake -B build -DGGML_CUDA=ON
cmake --build build --config Release -j
```

### 3. 启动服务

```bash
# 主模型服务 (端口 9999)
./build/bin/llama-server \
    -m models/Qwen3.5-35B-A3B-GGUF/Qwen_Qwen3.5-35B-A3B-Q4_K_M.gguf \
    -c 131072 \
    --host 0.0.0.0 \
    --port 9999 \
    -ngl 99 \
    --threads 16 \
    --cache-type-k q8_0 \
    --parallel 1 \
    --jinja

# Embedding 服务 (端口 9998)
./build/bin/llama-server \
    -m models/bge-m3-gguf/bge-m3-f16.gguf \
    --host 0.0.0.0 \
    --port 9998 \
    -ngl 99 \
    --threads 4 \
    --embeddings \
    --pooling mean
```

### 4. 测试 API

```bash
# Chat
curl http://localhost:9999/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "qwen",
    "messages": [{"role": "user", "content": "Hello!"}],
    "temperature": 0.6
  }'

# Embedding
curl http://localhost:9998/v1/embeddings \
  -H "Content-Type: application/json" \
  -d '{"input": "Hello world", "model": "bge-m3"}'

# Health
curl http://localhost:9999/health
```

## ⚠️ 踩坑记录

### 1. `--temp 0` 导致乱码

**问题**：128k context + `--temp 0` 会输出乱码

**原因**：llama.cpp sampling bug

**解决**：使用 `--temp 0.6` 或更高

### 2. `--parallel` 分割 context

**问题**：`--parallel 4` 会把 128k 分成 4 份，每个请求只能用 32k

**解决**：使用 `--parallel 1` 让单个请求独占全部 context

### 3. `--jinja` 段错误

**问题**：某些情况下 `--jinja` 会导致段错误

**排查**：
- 先用小 context (4k) 测试
- 确保没有其他进程占用 GPU
- 检查模型文件完整性

### 4. aarch64 编译问题

**问题**：ARM64 + CUDA 编译时 iqk 模块报错

**解决**：在 CMakeLists.txt 添加：
```cmake
if(CMAKE_SYSTEM_PROCESSOR MATCHES aarch64)
  set_source_files_properties(iqk/*.cpp PROPERTIES 
    COMPILE_OPTIONS "-D__ARM_FEATURE_DOTPROD=1;-march=armv8.2-a+dotprod+fp16")
endif()
```

## 📁 目录结构

```
.
├── models/
│   ├── Qwen3.5-35B-A3B-GGUF/
│   │   └── Qwen_Qwen3.5-35B-A3B-Q4_K_M.gguf
│   └── bge-m3-gguf/
│       └── bge-m3-f16.gguf
├── scripts/
│   ├── start-main.sh
│   ├── start-embed.sh
│   └── stop-all.sh
└── README.md
```

## 🔧 OpenClaw 配置

```json
{
  "models": {
    "providers": {
      "dgx-qwen35": {
        "baseUrl": "http://127.0.0.1:9999/v1",
        "apiKey": "not-needed",
        "api": "openai-completions",
        "models": [{
          "id": "Qwen3.5-35B-A3B-128k",
          "name": "Qwen3.5-35B-A3B 128k (GGUF)",
          "input": ["text"],
          "contextWindow": 131072,
          "maxTokens": 8192
        }]
      }
    }
  },
  "agents": {
    "defaults": {
      "memorySearch": {
        "enabled": true,
        "provider": "openai",
        "model": "bge-m3",
        "remote": {
          "baseUrl": "http://127.0.0.1:9998/v1",
          "apiKey": "not-needed"
        }
      }
    }
  }
}
```

## 📈 性能参考

| 指标 | 数值 |
|------|------|
| 主模型 VRAM | ~23 GB |
| Embedding VRAM | ~1.6 GB |
| 首 token 延迟 | ~2-5s |
| 生成速度 | ~15-25 tok/s |

## 📝 License

MIT

## 🙏 致谢

- [ik_llama.cpp](https://github.com/ikawrakow/ik_llama.cpp) - 性能优化版 llama.cpp
- [Qwen](https://github.com/QwenLM/Qwen3) - Qwen 模型
- [bge-m3](https://huggingface.co/BAAI/bge-m3) - Embedding 模型
