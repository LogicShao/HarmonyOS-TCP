import { BusinessError } from '@kit.BasicServicesKit';
import { http, socket } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import fs from '@ohos.file.fs';
import web_webview from '@ohos.web.webview';
import {
  FileEntry,
  FileMeta,
  GlobalThisWithAppDirs,
  IncomingFile,
  InputActions,
  MsgData,
  MsgType,
  ServerMessageListActions,
  ToggleActions,
  TypeCheck
} from '../components/server/ServerTypes';
import { FileReceiveStatus } from '../components/server/FileReceiveStatus';
import { ServerControlButton } from '../components/server/ServerControlButton';
import { ServerHeader } from '../components/server/ServerHeader';
import { ServerInputBar } from '../components/server/ServerInputBar';
import { ServerMessageList } from '../components/server/ServerMessageList';

const STATUS_INIT = '未启动';
const STATUS_STOPPED = '已停止';
const STATUS_WAITING = '等待连接';
const STATUS_CONNECTED = '已连接';

const SEND_HINT_SENT = '已发送';
const SEND_HINT_NO_CLIENT = '未连接客户端';

const SYSTEM_SENDER = '系统';
const SERVER_SENDER = '服务端';

interface LinkInfo {
  url: string;
  title: string;
  description: string;
}

@Entry
@Component
struct ChatServerUI {
  @State status: string = STATUS_INIT;
  @State msgs: MsgData[] = [];
  @State clientCount: number = 0;
  @State inputText: string = '';
  @State sendHint: string = '';
  @State fileInfo: string = '';
  @State fileProgress: number = 0;
  @State receivedFiles: FileEntry[] = [];
  @State showChatImagePreview: boolean = false;
  @State chatImagePreviewSrc: string = '';
  @State showLinkPreview: boolean = false;
  @State showWebView: boolean = false;
  @State webUrl: string = '';
  @State linkInfo: LinkInfo = { url: '', title: '', description: '' };
  @State isLoadingLink: boolean = false;
  private server: socket.TCPSocketServer = socket.constructTCPSocketServerInstance();
  private serverIP: string = '127.0.0.1';
  private serverPort: number = 8080;
  private webController: web_webview.WebviewController = new web_webview.WebviewController();
  private clients: Set<socket.TCPSocketConnection> = new Set();
  private incomingFiles: Map<socket.TCPSocketConnection, IncomingFile> = new Map();
  private readonly frameMagic: number = 0xCAFE;
  private readonly frameHeaderSize: number = 7;
  private readonly frameTypeJson: number = 1;
  private readonly frameTypeFile: number = 2;
  private recvBuffers: Map<socket.TCPSocketConnection, Uint8Array> = new Map();
  private linkUrlPattern: RegExp =
    /(https?:\/\/)?(www\.)?[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b([-a-zA-Z0-9()@:%_\+.~#?&//=]*)/gi;

  private isFileMeta(obj: object): boolean {
    return obj && typeof obj === 'object' && (obj as TypeCheck).type === 'file_meta';
  }

  aboutToDisappear() {
    this.clients.forEach(client => {
      client.close();
    });
    this.clients.clear();
    this.server.off('connect');

    this.incomingFiles.forEach((file, client) => {
      this.finishReceiveFileForClient(client, true);
    });
    this.incomingFiles.clear();
    this.recvBuffers.clear();
  }

  private packFrame(type: number, payload: Uint8Array): Uint8Array {
    const header = new Uint8Array(this.frameHeaderSize);
    const view = new DataView(header.buffer);
    view.setUint16(0, this.frameMagic);
    view.setUint8(2, type);
    view.setUint32(3, payload.byteLength);
    const out = new Uint8Array(this.frameHeaderSize + payload.byteLength);
    out.set(header, 0);
    out.set(payload, this.frameHeaderSize);
    return out;
  }

  private sendFrameToClient(
    client: socket.TCPSocketConnection,
    type: number,
    payload: Uint8Array,
    cb?: (err: BusinessError) => void
  ): void {
    const frame = this.packFrame(type, payload);
    try {
      client.send({ data: frame.buffer }, (err: BusinessError) => {
        if (cb) {
          cb(err);
        } else if (err) {
          console.error('广播发送失败:', err);
        }
      });
    } catch (err) {
      console.error('广播异常:', err);
    }
  }

  private broadcastFrame(type: number, payload: Uint8Array, exclude?: socket.TCPSocketConnection): void {
    this.clients.forEach(client => {
      if (!exclude || client !== exclude) {
        this.sendFrameToClient(client, type, payload);
      }
    });
  }

  start() {
    this.server.listen({
      address: this.serverIP,
      port: this.serverPort
    }, (err: BusinessError) => {
      if (err) {
        console.error('启动失败:', err);
        this.addSysMsg('启动失败');
        return;
      }

      this.status = STATUS_WAITING;
      this.server.on('connect', (client: socket.TCPSocketConnection) => {
        this.clients.add(client);
        this.recvBuffers.set(client, new Uint8Array(0));
        this.clientCount = this.clients.size;
        this.status = STATUS_CONNECTED;
        this.addSysMsg(`客户端已连接，当前连接数: ${this.clientCount}`);

        client.on('message', (data: socket.SocketMessageInfo) => {
          this.handleIncomingData(new Uint8Array(data.message), client);
        });

        client.on('close', () => {
          this.clients.delete(client);
          this.recvBuffers.delete(client);
          this.clientCount = this.clients.size;

          if (this.incomingFiles.has(client)) {
            this.addSysMsg('客户端断开，中断文件接收');
            this.finishReceiveFileForClient(client, true);
          }

          if (this.clientCount === 0) {
            this.status = STATUS_WAITING;
          }
          this.addSysMsg(`客户端已断开，当前连接数: ${this.clientCount}`);
        });
      });
    });
  }

  stop() {
    this.clients.forEach(client => {
      client.close();
    });
    this.clients.clear();
    this.clientCount = 0;
    this.status = STATUS_STOPPED;

    this.incomingFiles.forEach((file, client) => {
      this.finishReceiveFileForClient(client, true);
    });
    this.incomingFiles.clear();
    this.recvBuffers.clear();

    this.addSysMsg('服务器已停止');
  }

  private handleIncomingData(chunk: Uint8Array, senderClient: socket.TCPSocketConnection) {
    const existing = this.recvBuffers.get(senderClient) || new Uint8Array(0);
    let buffer = this.concatBuffers(existing, chunk);
    while (buffer.length >= this.frameHeaderSize) {
      const view = new DataView(buffer.buffer, buffer.byteOffset, buffer.byteLength);
      if (view.getUint16(0) !== this.frameMagic) {
        buffer = buffer.slice(1);
        continue;
      }
      const type = view.getUint8(2);
      const length = view.getUint32(3);
      const frameLen = this.frameHeaderSize + length;
      if (buffer.length < frameLen) {
        break;
      }
      const payload = buffer.slice(this.frameHeaderSize, frameLen);
      buffer = buffer.slice(frameLen);
      this.handleFrame(type, payload, senderClient);
    }
    this.recvBuffers.set(senderClient, buffer);
  }

  private concatBuffers(a: Uint8Array, b: Uint8Array): Uint8Array {
    if (a.length === 0) {
      return b;
    }
    const out = new Uint8Array(a.length + b.length);
    out.set(a, 0);
    out.set(b, a.length);
    return out;
  }

  private handleFrame(type: number, payload: Uint8Array, senderClient: socket.TCPSocketConnection) {
    if (type === this.frameTypeFile) {
      const incomingFile = this.incomingFiles.get(senderClient);
      if (incomingFile) {
        this.appendFileChunk(payload, senderClient, incomingFile);
      }
      return;
    }
    if (type !== this.frameTypeJson) {
      return;
    }
    this.handleJsonPayload(payload, senderClient);
  }

  private handleJsonPayload(payload: Uint8Array, senderClient: socket.TCPSocketConnection) {
    try {
      const decoder = new util.TextDecoder('utf-8');
      const text = decoder.decode(payload);
      const msg: MsgData | FileMeta = JSON.parse(text);
      if (this.isFileMeta(msg)) {
        this.startReceiveFile(msg as FileMeta, senderClient, payload);
        return;
      }
      const rawMsg = msg as MsgData;
      let msgType = rawMsg.type;
      let linkUrl = rawMsg.linkUrl;
      if (msgType === MsgType.TEXT && rawMsg.content) {
        const links = this.extractLinks(rawMsg.content);
        if (links.length > 0) {
          msgType = MsgType.LINK;
          linkUrl = links[0];
        }
      }
      if (msgType === MsgType.LINK && !linkUrl && rawMsg.content) {
        const links = this.extractLinks(rawMsg.content);
        if (links.length > 0) {
          linkUrl = links[0];
        }
      }
      const chatMsg: MsgData = {
        type: msgType,
        content: rawMsg.content,
        sender: rawMsg.sender,
        time: rawMsg.time,
        isMine: false,
        linkUrl: linkUrl
      };
      this.msgs = [...this.msgs, chatMsg];
      if (chatMsg.type === MsgType.LINK && chatMsg.linkUrl) {
        this.fetchLinkPreview(chatMsg.linkUrl, true);
      }
      this.broadcastFrame(this.frameTypeJson, payload, senderClient);
    } catch (error) {
      console.error('消息解析失败:', error);
      console.error('错误详情:', JSON.stringify(error));
      try {
        const rawText = Array.from(payload).map(b => b.toString(16)).join(' ');
        this.addSysMsg(`收到原始数据: ${rawText}`);
      } catch (e) {
        this.addSysMsg('收到无法解析的消息');
      }
    }
  }

  private startReceiveFile(
    meta: FileMeta,
    senderClient: socket.TCPSocketConnection,
    payload?: Uint8Array
  ) {
    if (this.incomingFiles.has(senderClient)) {
      this.addSysMsg('该客户端正在接收文件，已忽略新的文件请求');
      return;
    }
    const baseDir = this.getSaveDir();
    const safeName = this.safeFileName(meta.name);
    const path = `${baseDir}/tcp_recv_${Date.now()}_${safeName}`;
    try {
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);

      const incomingFile: IncomingFile = {
        name: meta.name,
        size: meta.size,
        received: 0,
        fd: file.fd,
        path: path,
        sender: meta.sender || '客户端',
        time: meta.time || Date.now()
      };

      this.incomingFiles.set(senderClient, incomingFile);

      this.fileInfo = `接收文件: ${meta.name}`;
      this.fileProgress = 0;
      this.addSysMsg(`开始接收文件: ${meta.name} (${meta.size} bytes) 来自客户端`);

      const encoder: util.TextEncoder = new util.TextEncoder();
      const encodedData = payload || encoder.encode(JSON.stringify(meta));
      this.broadcastFrame(this.frameTypeJson, encodedData, senderClient);
    } catch (err) {
      console.error('创建文件失败:', err);
      this.addSysMsg('创建文件失败');
    }
  }

  private appendFileChunk(chunk: Uint8Array, senderClient: socket.TCPSocketConnection, incomingFile: IncomingFile) {
    try {
      fs.writeSync(incomingFile.fd, chunk.buffer);
    } catch (err) {
      console.error('写入文件失败:', err);
      this.addSysMsg('写入文件失败');
      this.finishReceiveFileForClient(senderClient, true);
      return;
    }

    incomingFile.received += chunk.byteLength;
    this.broadcastFrame(this.frameTypeFile, chunk, senderClient);
    const percent = Math.floor((incomingFile.received / incomingFile.size) * 100);
    this.fileProgress = Math.min(100, percent);
    this.fileInfo = `接收中: ${incomingFile.name} ${incomingFile.received}/${incomingFile.size}`;
    if (incomingFile.received >= incomingFile.size) {
      const savedPath = incomingFile.path;
      const entry: FileEntry = {
        name: incomingFile.name,
        path: savedPath,
        size: incomingFile.size,
        time: Date.now()
      };
      const fileMsg: MsgData = {
        type: MsgType.FILE,
        content: incomingFile.name,
        sender: incomingFile.sender || '客户端',
        time: incomingFile.time || Date.now(),
        isMine: false,
        fileName: incomingFile.name,
        filePath: savedPath,
        fileSize: incomingFile.size,
        fileIsImage: this.isImageFile(incomingFile.name),
        fileText: this.buildFileTextPreview(savedPath, incomingFile.name)
      };
      this.msgs = [...this.msgs, fileMsg];
      this.finishReceiveFileForClient(senderClient, false);
      this.fileInfo = `已保存到: ${savedPath}`;
      this.fileProgress = 100;
      this.addSysMsg(`文件接收完成: ${savedPath}`);
      this.receivedFiles = [entry, ...this.receivedFiles];
    }
  }

  private finishReceiveFileForClient(client: socket.TCPSocketConnection, force: boolean) {
    const incomingFile = this.incomingFiles.get(client);
    if (!incomingFile) {
      return;
    }

    try {
      fs.closeSync(incomingFile.fd);
    } catch (err) {
      console.error('关闭文件失败:', err);
    }

    if (force) {
      this.addSysMsg(`文件接收被中断: ${incomingFile.name}`);
    }

    this.incomingFiles.delete(client);

    if (this.incomingFiles.size === 0) {
      this.fileInfo = '';
      this.fileProgress = 0;
    }
  }

  private safeFileName(name: string): string {
    return name.replace(/[\\/]/g, '_');
  }

  private getSaveDir(): string {
    const appFiles = (globalThis as GlobalThisWithAppDirs).APP_FILES_DIR;
    return appFiles || '/data/storage/el2/base/haps/entry/files';
  }

  private isTxtFile(name: string): boolean {
    const lower = name.toLowerCase();
    return lower.endsWith('.txt') || lower.endsWith('.md') || lower.endsWith('.json')
      || lower.endsWith('.xml') || lower.endsWith('.html') || lower.endsWith('.css')
      || lower.endsWith('.js');
  }

  private openChatImagePreview(path: string) {
    if (!path) {
      return;
    }
    this.chatImagePreviewSrc = this.buildImageSrc(path);
    this.showChatImagePreview = true;
  }

  private closeChatImagePreview() {
    this.showChatImagePreview = false;
    this.chatImagePreviewSrc = '';
  }

  private isImageFile(name: string): boolean {
    const lower = name.toLowerCase();
    return lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg')
      || lower.endsWith('.gif') || lower.endsWith('.bmp') || lower.endsWith('.webp');
  }

  private buildImageSrc(path: string): string {
    if (!path) {
      return '';
    }
    if (path.includes('://')) {
      return path;
    }
    return `file://${path}`;
  }

  private readTextFile(path: string): string {
    const stat = fs.statSync(path);
    const maxBytes = 64 * 1024;
    const size = Math.min(stat.size, maxBytes);
    if (size <= 0) {
      return '';
    }
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    const buffer = new ArrayBuffer(size);
    const readLen = fs.readSync(file.fd, buffer);
    fs.closeSync(file);
    const decoder = new util.TextDecoder('utf-8');
    return decoder.decode(new Uint8Array(buffer.slice(0, readLen)));
  }

  private buildFileTextPreview(path: string, name: string): string {
    if (!path || !this.isTxtFile(name)) {
      return '';
    }
    try {
      const content = this.readTextFile(path);
      return this.truncateFileText(content);
    } catch (err) {
      console.error('读取文件失败:', err);
      return '';
    }
  }

  private truncateFileText(content: string): string {
    const trimmed = content.trim();
    if (!trimmed) {
      return '';
    }
    const maxChars = 400;
    if (trimmed.length <= maxChars) {
      return trimmed;
    }
    return `${trimmed.slice(0, maxChars)}...`;
  }

  private normalizeLink(url: string): string {
    if (!url) {
      return '';
    }
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    return `http://${url}`;
  }

  private extractLinks(text: string): string[] {
    const matches = text.match(this.linkUrlPattern);
    if (!matches) {
      const trimmed = text.trim();
      if (trimmed && !trimmed.includes(' ') && trimmed.includes('.')) {
        const normalized = this.normalizeLink(trimmed);
        return normalized ? [normalized] : [];
      }
      return [];
    }
    return matches.map((link) => this.normalizeLink(link)).filter((link) => link);
  }

  private decodeHtmlResult(result: string | ArrayBuffer | Uint8Array | undefined): string {
    if (!result) {
      return '';
    }
    if (typeof result === 'string') {
      return result;
    }
    const decoder = new util.TextDecoder('utf-8');
    if (result instanceof ArrayBuffer) {
      return decoder.decode(new Uint8Array(result));
    }
    if (result instanceof Uint8Array) {
      return decoder.decode(result);
    }
    return '';
  }

  async fetchLinkPreview(url: string, keepWebView: boolean = false) {
    const normalized = this.normalizeLink(url);
    if (!normalized || this.isLoadingLink) {
      return;
    }

    if (keepWebView) {
      this.showWebView = true;
      this.webUrl = normalized;
    } else {
      this.showWebView = false;
      this.webUrl = '';
    }

    this.isLoadingLink = true;
    this.linkInfo = {
      url: normalized,
      title: '正在加载链接信息...',
      description: normalized
    };
    this.showLinkPreview = true;

    try {
      const httpRequest = http.createHttp();
      httpRequest.request(normalized, {
        method: http.RequestMethod.GET,
        header: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
        }
      }, (err: BusinessError, data) => {
        try {
          if (!err && data && data.responseCode === 200) {
            const html = this.decodeHtmlResult(data.result as string | ArrayBuffer | Uint8Array);
            const titleMatch = html.match(/<title[^>]*>([^<]+)<\/title>/i);
            const descMatch = html.match(/<meta[^>]*name=["']description["'][^>]*content=["']([^"']+)["']/i) ||
            html.match(/<meta[^>]*content=["']([^"']+)["'][^>]*name=["']description["']/i);

            this.linkInfo = {
              url: normalized,
              title: titleMatch ? titleMatch[1].trim() : '网页链接',
              description: descMatch ? descMatch[1].trim() : normalized
            };
          } else {
            this.linkInfo = {
              url: normalized,
              title: '网页链接',
              description: normalized
            };
          }
        } catch (parseErr) {
          console.error('解析网页失败:', parseErr);
          this.linkInfo = {
            url: normalized,
            title: '网页链接',
            description: normalized
          };
        } finally {
          httpRequest.destroy();
          this.isLoadingLink = false;
        }
      });
    } catch (error) {
      this.linkInfo = {
        url: normalized,
        title: '网页链接',
        description: normalized
      };
      this.isLoadingLink = false;
    }
  }

  openLinkInWeb(url: string) {
    const normalized = this.normalizeLink(url);
    if (!normalized) {
      return;
    }
    this.linkInfo = {
      url: normalized,
      title: '正在加载...',
      description: normalized
    };
    this.showLinkPreview = true;
    this.showWebView = true;
    this.webUrl = normalized;
    void this.fetchLinkPreview(normalized, true);
  }

  closeLinkPreview() {
    this.showLinkPreview = false;
    this.linkInfo = { url: '', title: '', description: '' };
    this.showWebView = false;
    this.webUrl = '';
    this.isLoadingLink = false;
  }

  addSysMsg(content: string) {
    const sysMsg: MsgData = {
      type: MsgType.SYSTEM,
      content: content,
      sender: SYSTEM_SENDER,
      time: Date.now()
    };
    this.msgs = [...this.msgs, sysMsg];
  }

  sendMsg() {
    if (!this.inputText.trim()) {
      return;
    }
    if (this.clients.size === 0) {
      this.sendHint = SEND_HINT_NO_CLIENT;
      setTimeout(() => {
        this.sendHint = '';
      }, 2000);
      return;
    }
    const links = this.extractLinks(this.inputText);
    const msgType = links.length > 0 ? MsgType.LINK : MsgType.TEXT;
    const linkUrl = links.length > 0 ? links[0] : undefined;
    const msg: MsgData = {
      type: msgType,
      content: this.inputText,
      sender: SERVER_SENDER,
      time: Date.now(),
      isMine: true,
      linkUrl: linkUrl
    };
    const encoder: util.TextEncoder = new util.TextEncoder();
    const payload = encoder.encode(JSON.stringify({
      type: msg.type,
      content: msg.content,
      sender: msg.sender,
      time: msg.time,
      linkUrl: msg.linkUrl
    }));
    let sendCount = 0;
    const totalClients = this.clients.size;

    this.clients.forEach(client => {
      this.sendFrameToClient(client, this.frameTypeJson, payload, (err: BusinessError) => {
        if (err) {
          console.error('发送失败:', err);
        } else {
          sendCount++;
        }

        if (sendCount === totalClients) {
          this.msgs = [...this.msgs, msg];
          if (msg.type === MsgType.LINK && msg.linkUrl) {
            this.fetchLinkPreview(msg.linkUrl, true);
          }
          this.inputText = '';
          this.sendHint = SEND_HINT_SENT;
          setTimeout(() => {
            this.sendHint = '';
          }, 2000);
        }
      });
    });
  }

  build() {
    Stack() {
      Row() {
        Column() {
        ServerHeader({
          status: this.status,
          clientCount: this.clientCount,
          isConnected: this.status === STATUS_CONNECTED
        })

        ServerControlButton({
          isRunning: this.status === STATUS_WAITING || this.status === STATUS_CONNECTED,
          actions: new ToggleActions((): void => {
            if (this.status === STATUS_WAITING || this.status === STATUS_CONNECTED) {
              this.stop();
            } else {
              this.start();
            }
          })
        })

        if (this.fileInfo) {
          FileReceiveStatus({ info: this.fileInfo, progress: this.fileProgress })
        }

        ServerMessageList({
          msgs: this.msgs,
          actions: new ServerMessageListActions(
            (path: string): void => {
              this.openChatImagePreview(path);
            },
            (url: string): void => {
              this.openLinkInWeb(url);
            }
          )
        })

        ServerInputBar({
          text: this.inputText,
          placeholder: '服务端输入...',
          hint: this.sendHint,
          hintSuccess: this.sendHint === SEND_HINT_SENT,
          actions: new InputActions(
            (value: string): void => {
              this.inputText = value;
            },
            (): void => {
              this.sendMsg();
            }
          )
        })
        }
        .width('100%')
      }
      .justifyContent(FlexAlign.Start)
      .alignItems(VerticalAlign.Top)
      .width('100%')
      .height('100%')
      .backgroundColor('#FAFAFA')

      if (this.showChatImagePreview && this.chatImagePreviewSrc) {
        Stack() {
          Column() {
            Row() {
              Text('图片预览')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor('#333333')

              Blank()

              Button() {
                Row({ space: 4 }) {
                  Text('\u00d7')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#FFFFFF')
                  Text('退出预览')
                    .fontSize(12)
                    .fontColor('#FFFFFF')
                }
                .alignItems(VerticalAlign.Center)
              }
              .onClick(() => this.closeChatImagePreview())
              .height(32)
              .padding({ left: 10, right: 10 })
              .backgroundColor('#FF4D4F')
              .borderRadius(16)
            }
            .width('100%')
            .margin({ bottom: 12 })

            Image(this.chatImagePreviewSrc)
              .width('100%')
              .layoutWeight(1)
              .borderRadius(8)
              .objectFit(ImageFit.Contain)
          }
          .width('90%')
          .height('70%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0, 0, 0, 0.5)')
        .alignContent(Alignment.Center)
      }

      if (this.showLinkPreview) {
        Stack() {
          Column() {
            Row() {
              Text('网页预览')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor('#333333')

              Blank()

              Button() {
                Row({ space: 4 }) {
                  Text('\u00d7')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#FFFFFF')
                  Text('退出预览')
                    .fontSize(12)
                    .fontColor('#FFFFFF')
                }
                .alignItems(VerticalAlign.Center)
              }
              .onClick(() => this.closeLinkPreview())
              .height(32)
              .padding({ left: 10, right: 10 })
              .backgroundColor('#FF4D4F')
              .borderRadius(16)
            }
            .width('100%')
            .margin({ bottom: 12 })

            if (this.isLoadingLink) {
              Row() {
                LoadingProgress()
                  .color('#667eea')
                  .width(30)
                  .height(30)
                Text('正在加载...')
                  .fontSize(14)
                  .fontColor('#666666')
                  .margin({ left: 8 })
              }
              .width('100%')
              .height(60)
              .justifyContent(FlexAlign.Center)
            }

            if (!this.isLoadingLink && this.linkInfo.url) {
              Text(this.linkInfo.title)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#333333')
                .margin({ bottom: 8 })

              Text(this.linkInfo.description)
                .fontSize(12)
                .fontColor('#666666')
                .margin({ bottom: 12 })
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Button('在应用内打开')
                .onClick(() => {
                  this.showWebView = true;
                  this.webUrl = this.linkInfo.url;
                })
                .width('100%')
                .height(36)
                .backgroundColor('#667eea')
                .fontColor('#FFFFFF')
                .borderRadius(8)
            }

            if (this.showWebView && this.webUrl) {
              Web({ src: this.webUrl, controller: this.webController })
                .width('100%')
                .height(360)
                .margin({ top: 12 })
            }
          }
          .width('90%')
          .padding(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0, 0, 0, 0.5)')
        .alignContent(Alignment.Center)
      }
    }
    .width('100%')
    .height('100%')
  }
}
