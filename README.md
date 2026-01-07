# HarmonyOS TCP Chat App

## 项目简介
本项目包含 HarmonyOS 的 TCP 聊天客户端与服务端，使用 ArkUI + ArkTS 实现即时消息、文件传输、图片预览与网页链接预览。通信基于 TCP Socket，自定义 JSON 协议，文件通过同一条 TCP 连接进行分片传输。

## 目录结构
- `tcp_client/` 客户端工程
- `tcp_server/` 服务端工程

## 运行方式
1. 使用 DevEco Studio 打开项目并配置 HarmonyOS SDK。
2. 先运行服务端 `tcp_server`，再运行客户端 `tcp_client`。
3. 客户端在登录页输入用户名与服务器地址/端口连接（默认 127.0.0.1:8080）。

## 通信协议与传输流程
- 连接方式：TCP Socket（`@kit.NetworkKit`）。
- 统一帧协议：所有数据都封装为帧，避免粘包/拆包问题。
  - 帧结构：`[magic(2字节)][type(1字节)][length(4字节)][payload]`
  - `magic`：固定 `0xCAFE`。
  - `type`：`1=JSON`，`2=文件分片`。
  - `length`：payload 字节长度（与端一致，当前用默认大端）。
- 文本/链接消息：JSON 序列化后作为 type=1 帧发送。
- 文件传输：
  - 先发送 `file_meta` JSON 帧（包含 name/size/sender/time）。
  - 再发送多个文件分片帧（type=2，默认分片 4096 字节）。
  - 接收端按 `file_meta.size` 累计到完整文件后结束。
- 协议兼容：新旧协议不兼容，需客户端与服务端同时更新。

### 消息结构示例
- 普通文本/链接消息：
  - `type`: `text` / `link`
  - `content`: 文本内容
  - `sender`, `time`, `linkUrl`（链接可选）
- 文件元信息：
  - `type`: `file_meta`
  - `name`, `size`, `sender`, `time`

## 关键代码摘录与分析
以下片段来自项目源码，省略了部分 UI 文案/日志，仅保留关键逻辑以便理解实现细节。

### 1) 客户端：帧拆包与分发
路径：`tcp_client/entry/src/main/ets/pages/chat.ets`
```ts
private handleIncomingData(chunk: Uint8Array) {
  this.recvBuffer = this.concatBuffers(this.recvBuffer, chunk);
  while (this.recvBuffer.length >= this.frameHeaderSize) {
    const view = new DataView(this.recvBuffer.buffer, this.recvBuffer.byteOffset, this.recvBuffer.byteLength);
    if (view.getUint16(0) !== this.frameMagic) {
      this.recvBuffer = this.recvBuffer.slice(1);
      continue;
    }
    const type = view.getUint8(2);
    const length = view.getUint32(3);
    const frameLen = this.frameHeaderSize + length;
    if (this.recvBuffer.length < frameLen) break;
    const payload = this.recvBuffer.slice(this.frameHeaderSize, frameLen);
    this.recvBuffer = this.recvBuffer.slice(frameLen);
    this.handleFrame(type, payload);
  }
}
```
要点：维护接收缓冲区，按帧头与长度切出完整 payload，再分发给 JSON 或文件分片处理。

### 2) 客户端：发送 JSON/文件分片帧
路径：`tcp_client/entry/src/main/ets/pages/chat.ets`
```ts
private sendJson(obj: object, cb?: (err: BusinessError) => void) {
  const payload = new util.TextEncoder().encode(JSON.stringify(obj));
  this.sendFrame(this.frameTypeJson, payload, cb);
}

private sendFileChunk(buffer: ArrayBuffer, offset: number, total: number, ...) {
  const end = Math.min(offset + this.chunkSize, total);
  const chunk = new Uint8Array(buffer.slice(offset, end));
  this.sendFrame(this.frameTypeFile, chunk, (err) => { /* ... */ });
}
```
要点：JSON 和文件分片都走统一帧协议，避免 TCP 粘包/拆包影响业务解析。

### 3) 服务端：帧拆包与广播
路径：`tcp_server/entry/src/main/ets/pages/tcp_server.ets`
```ts
private handleIncomingData(chunk: Uint8Array, senderClient: socket.TCPSocketConnection) {
  const existing = this.recvBuffers.get(senderClient) || new Uint8Array(0);
  let buffer = this.concatBuffers(existing, chunk);
  while (buffer.length >= this.frameHeaderSize) {
    const view = new DataView(buffer.buffer, buffer.byteOffset, buffer.byteLength);
    if (view.getUint16(0) !== this.frameMagic) { buffer = buffer.slice(1); continue; }
    const type = view.getUint8(2);
    const length = view.getUint32(3);
    const frameLen = this.frameHeaderSize + length;
    if (buffer.length < frameLen) break;
    const payload = buffer.slice(this.frameHeaderSize, frameLen);
    buffer = buffer.slice(frameLen);
    this.handleFrame(type, payload, senderClient);
  }
  this.recvBuffers.set(senderClient, buffer);
}
```
要点：服务端为每个连接维护独立缓冲区，保证拆包不互相干扰。

### 4) 聊天气泡文件预览
路径：`tcp_client/entry/src/main/ets/components/chat/MessageList.ets`
```ts
if (!msg.fileIsImage && msg.fileText) {
  Text(msg.fileText)
    .maxLines(6)
    .textOverflow({ overflow: TextOverflow.Ellipsis });
}
if (msg.fileIsImage && msg.filePath) {
  Image(this.buildImageSrc(msg.filePath))
    .onClick(() => this.actions.onPreviewImage?.(msg.filePath!));
}
```
要点：文本文件预览直接渲染在气泡内，图片显示缩略图并支持点击预览。

### 5) 文本预览缓存（接收端）
路径：`tcp_client/entry/src/main/ets/pages/chat.ets`
```ts
this.incomingFile = {
  name: meta.name,
  size: meta.size,
  fd: file.fd,
  path,
  previewBuffer: this.isTxtFile(meta.name) ? new Uint8Array(this.previewMaxBytes) : undefined,
  previewSize: 0
};
```
要点：接收时缓存前 64KB 作为文本预览，避免二次读文件导致错误。

## 客户端实现（tcp_client）
### 核心页面
- `entry/src/main/ets/pages/chat.ets`
  - TCP 连接管理：绑定端口、连接、断线处理、重连。
  - 消息收发：帧协议拆包/组包，解析 JSON 与文件分片。
  - 文件发送：本地文件读取为 ArrayBuffer 后分片发送。
  - HTTP 下载：通过 `@kit.NetworkKit` 的 `http` 下载，再走 TCP 发送。
  - 文本预览：在聊天气泡中展示文本文件预览（截断到 400 字符）。
  - 图片预览：点击聊天气泡中的图片进入大图预览。
  - 链接预览：抓取网页标题/描述，支持 WebView 内打开。

### 文本预览逻辑
- 文本文件类型：`.txt .md .json .xml .html .css .js`。
- 发送端：从内存 buffer 直接生成预览，避免二次读文件。
- 接收端：接收分片时缓存前 64KB，文件接收完成后解码预览。
- 预览展示位置：聊天气泡内（`MessageList.ets`），与服务端一致。

### 组件结构
- `components/chat/ChatHeader.ets`：连接状态与用户信息。
- `components/chat/MessageList.ets`：消息列表、文件/图片/链接展示。
- `components/chat/FileTransferPanel.ets`：HTTP 下载与本地上传入口。
- `components/chat/FileListsPanel.ets`：文件历史列表（可收起“已上传文件”）。
- `components/chat/InputBar.ets`：输入框与发送按钮。
- `components/chat/EmojiPanel.ets`：表情选择。

### 文件列表说明
- “已上传文件”：包含本地上传文件和 HTTP 下载后发送的文件。
- “已下载文件”：仅包含从服务端接收的文件。

## 服务端实现（tcp_server）
- `entry/src/main/ets/pages/tcp_server.ets`
  - TCP Server 启停与连接管理。
  - 帧协议拆包/组包，解析 JSON 与文件分片。
  - 多客户端广播：接收消息后广播给其它客户端。
  - 文件接收：根据 `file_meta` 初始化文件写入，分片写入并跟踪进度。
  - 文件消息：生成 `MsgData` 并附带文本预览/图片信息。

### 组件结构
- `components/server/ServerHeader.ets`：服务器状态与连接数。
- `components/server/ServerControlButton.ets`：启动/停止控制。
- `components/server/FileReceiveStatus.ets`：文件接收进度显示。
- `components/server/ServerMessageList.ets`：消息列表与文件预览气泡。
- `components/server/ServerInputBar.ets`：服务端发送输入框。

## 支持的文件类型
- 文本：`.txt .md .json .xml .html .css .js`
- 图片：`.png .jpg .jpeg .gif .bmp .webp`

## 关键文件索引
- 客户端：`tcp_client/entry/src/main/ets/pages/chat.ets`
- 客户端消息列表：`tcp_client/entry/src/main/ets/components/chat/MessageList.ets`
- 服务端主页面：`tcp_server/entry/src/main/ets/pages/tcp_server.ets`
- 服务端消息列表：`tcp_server/entry/src/main/ets/components/server/ServerMessageList.ets`
