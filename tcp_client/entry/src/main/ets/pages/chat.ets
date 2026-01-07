import { BusinessError } from '@kit.BasicServicesKit';
import { http, socket } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import fs from '@ohos.file.fs';
import { APP_FILES_DIR } from '../entryability/EntryAbility';
import router from '@ohos.router';
import web_webview from '@ohos.web.webview';
import picker from '@ohos.file.picker';
import { ChatHeader } from '../components/chat/ChatHeader';
import { MessageList } from '../components/chat/MessageList';
import { FileTransferPanel } from '../components/chat/FileTransferPanel';
import { FileListsPanel } from '../components/chat/FileListsPanel';
import { EmojiPanel } from '../components/chat/EmojiPanel';
import { InputBar } from '../components/chat/InputBar';
import {
  ChatHeaderActions,
  EmojiPanelActions,
  FileEntry,
  FileTransferActions,
  InputBarActions,
  MessageListActions,
  MsgData,
  MsgType,
  formatFileSize
} from '../components/chat/ChatTypes';

// Router参数接口
interface RouterParams {
  username?: string;
  serverAddress?: string;
  serverPort?: string;
}

interface LinkInfo {
  url: string;
  title: string;
  description: string;
}

interface FileMeta {
  type: 'file_meta';
  name: string;
  size: number;
  sender: string;
  time: number;
}

interface IncomingFile {
  name: string;
  size: number;
  received: number;
  fd: number;
  path: string;
  sender: string;
  time: number;
  previewBuffer?: Uint8Array;
  previewSize?: number;
}

interface TypeCheck {
  type: string;
}

type HttpResult = string | ArrayBuffer | Uint8Array | Record<string, string | number | boolean | null>;

interface FileReadInfo {
  fd: number;
  size: number;
  path: string;
}

@Entry
@Component
struct ChatPage {
  @State text: string = '';
  @State status: string = '未连接';
  @State sendResult: string = '';
  @State msgs: MsgData[] = [];
  @State showEmojis: boolean = false;
  @State showFilePanel: boolean = false;
  @State filePanelMode: string = '';
  @State httpUrl: string = '';
  @State downloadStatus: string = '';
  @State downloadProgress: number = 0;
  @State uploadStatus: string = '';
  @State uploadProgress: number = 0;
  @State receiveStatus: string = '';
  @State receiveProgress: number = 0;
  @State fileName: string = '';
  @State fileSize: number = 0;
  @State downloadedFiles: FileEntry[] = [];
  @State showLinkPreview: boolean = false;
  @State showChatImagePreview: boolean = false;
  @State chatImagePreviewSrc: string = '';
  @State showWebView: boolean = false;
  @State webUrl: string = '';
  @State linkInfo: LinkInfo = { url: '', title: '', description: '' };
  @State isLoadingLink: boolean = false;
  @State showFilePicker: boolean = false;
  @State selectedFileName: string = '';
  @State selectedFileSize: number = 0;
  @State selectedFilePath: string = '';
  @State isUploadingFile: boolean = false;
  @State uploadedFiles: FileEntry[] = [];
  @State showUploadedFiles: boolean = true;
  @State emojis: string[] = [
    '😊', '❤️', '👍', '😂', '😮', '😢', '😜', '🎉', '🔥', '💯', '👏', '🙌'
  ];
  private client: socket.TCPSocket = socket.constructTCPSocketInstance();
  private webController: web_webview.WebviewController = new web_webview.WebviewController();
  private clientToken: number = 0;
  private server: socket.NetAddress = {
    address: '127.0.0.1',
    port: 8080
  };
  private name: string = '用户' + Math.floor(Math.random() * 1000);
  private readonly chunkSize: number = 4096;
  private readonly previewMaxBytes: number = 64 * 1024;
  private readonly frameMagic: number = 0xCAFE;
  private readonly frameHeaderSize: number = 7;
  private readonly frameTypeJson: number = 1;
  private readonly frameTypeFile: number = 2;
  private recvBuffer: Uint8Array = new Uint8Array(0);
  private incomingFile: IncomingFile | null = null;
  private linkUrlPattern: RegExp =
    /(https?:\/\/)?(www\.)?[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b([-a-zA-Z0-9()@:%_\+.~#?&//=]*)/gi;

  aboutToAppear() {
    const params = router.getParams() as RouterParams;
    if (params && params.username) {
      this.name = params.username;
    }
    if (params && params.serverAddress) {
      this.server.address = params.serverAddress;
    }
    if (params && params.serverPort) {
      this.server.port = parseInt(params.serverPort);
    }

    this.reset();
    this.autoConnect();
  }

  aboutToDisappear() {
    this.finishReceiveFile(true);
    this.client.close();
  }

  autoConnect() {
    const token = this.clientToken;
    const client = this.client;
    client.bind({ address: '0.0.0.0', port: 0 }, (bindErr: BusinessError) => {
      if (token !== this.clientToken) {
        return;
      }
      if (bindErr) {
        this.status = '绑定失败';
        return;
      }
      client.connect({ address: this.server });
    });
  }

  private manualReconnect() {
    this.status = '连接中';
    this.addSysMsg('正在重连...');
    this.reset();
    this.autoConnect();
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

  private logout() {
    this.finishReceiveFile(true);
    this.showEmojis = false;
    this.showFilePanel = false;
    this.showLinkPreview = false;
    this.showChatImagePreview = false;
    this.showWebView = false;
    try {
      this.client.close();
    } catch (e) {
    }
    this.status = '未连接';
    router.replaceUrl({ url: 'pages/login' });
  }

  reset() {
    const previous = this.client;
    this.clientToken += 1;
    const token = this.clientToken;
    try {
      previous.close();
    } catch (e) {
    }

    const client = socket.constructTCPSocketInstance();
    this.client = client;
    this.recvBuffer = new Uint8Array(0);

    client.on('connect', () => {
      if (token !== this.clientToken) {
        return;
      }
      this.status = '已连接';
      this.addSysMsg(`已连接到服务器 (${this.server.address}:${this.server.port})`);
    });

    client.on('close', () => {
      if (token !== this.clientToken) {
        return;
      }
      this.status = '连接已关闭';
      this.addSysMsg('连接已断开');
    });

    client.on('message', (data: socket.SocketMessageInfo) => {
      if (token !== this.clientToken) {
        return;
      }
      this.handleIncomingData(new Uint8Array(data.message));
    });

    client.on('error', (err: BusinessError) => {
      if (token !== this.clientToken) {
        return;
      }
      console.error('连接错误:', err);
      this.status = '连接失败';
    });
  }

  private isFileMeta(obj: object): boolean {
    return obj && typeof obj === 'object' && (obj as TypeCheck).type === 'file_meta';
  }

  private buildReceivePath(name: string): string {
    const baseDir = APP_FILES_DIR || '/data/storage/el2/base/haps/entry/files';
    const safeName = name.replace(/[\\/]/g, '_');
    return `${baseDir}/tcp_recv_${Date.now()}_${safeName}`;
  }

  private startReceiveFile(meta: FileMeta) {
    if (this.incomingFile) {
      this.addSysMsg('当前有文件在接收，已忽略新的文件');
      return;
    }
    if (!(meta.size > 0)) {
      this.addSysMsg('接收到空文件，已忽略');
      return;
    }
    const path = this.buildReceivePath(meta.name);
    try {
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);
      this.incomingFile = {
        name: meta.name,
        size: meta.size,
        received: 0,
        fd: file.fd,
        path: path,
        sender: meta.sender,
        time: meta.time,
        previewBuffer: this.isTxtFile(meta.name) ? new Uint8Array(this.previewMaxBytes) : undefined,
        previewSize: 0
      };
      this.receiveStatus = `接收文件: ${meta.name}`;
      this.receiveProgress = 0;
      this.addSysMsg(`开始接收文件: ${meta.name} (${formatFileSize(meta.size)})`);
    } catch (err) {
      console.error('创建文件失败:', err);
      this.receiveStatus = '创建文件失败';
      this.receiveProgress = 0;
    }
  }

  private appendFileChunk(chunk: Uint8Array) {
    const incoming = this.incomingFile;
    if (!incoming) {
      return;
    }
    if (incoming.previewBuffer && typeof incoming.previewSize === 'number') {
      const remaining = this.previewMaxBytes - incoming.previewSize;
      if (remaining > 0) {
        const copyLen = Math.min(remaining, chunk.byteLength);
        incoming.previewBuffer.set(chunk.subarray(0, copyLen), incoming.previewSize);
        incoming.previewSize += copyLen;
      }
    }
    try {
      fs.writeSync(incoming.fd, chunk.buffer);
    } catch (err) {
      console.error('写入文件失败:', err);
      this.receiveStatus = '接收失败';
      this.receiveProgress = 0;
      this.finishReceiveFile(true);
      setTimeout(() => {
        this.receiveStatus = '';
      }, 3000);
      return;
    }

    incoming.received += chunk.byteLength;
    const percent = Math.floor((incoming.received / incoming.size) * 100);
    this.receiveProgress = Math.min(100, percent);
    this.receiveStatus = `接收中: ${incoming.name} ${incoming.received}/${incoming.size}`;

    if (incoming.received >= incoming.size) {
      const entry: FileEntry = {
        name: incoming.name,
        path: incoming.path,
        size: incoming.size,
        time: Date.now()
      };
      let fileText = '';
      if (incoming.previewBuffer && typeof incoming.previewSize === 'number') {
        try {
          const decoder = new util.TextDecoder('utf-8');
          const preview = decoder.decode(incoming.previewBuffer.slice(0, incoming.previewSize));
          fileText = this.truncateFileText(preview);
        } catch (err) {
          console.error('解码文本预览失败:', err);
        }
      }
      if (!fileText) {
        fileText = this.buildFileTextPreview(incoming.path, incoming.name);
      }
      this.downloadedFiles = [entry, ...this.downloadedFiles];
      const fileMsg: MsgData = {
        type: MsgType.FILE,
        content: incoming.name,
        sender: incoming.sender || '??',
        time: Date.now(),
        isMine: incoming.sender === this.name,
        fileName: incoming.name,
        fileSize: incoming.size,
        filePath: incoming.path,
        fileIsImage: this.isImageFile(incoming.name),
        fileText: fileText
      };
      this.msgs = [...this.msgs, fileMsg];
      this.receiveStatus = `已保存: ${incoming.name}`;
      this.receiveProgress = 100;
      this.addSysMsg(`文件接收完成: ${incoming.name}`);
      this.finishReceiveFile(false);
      setTimeout(() => {
        this.receiveStatus = '';
        this.receiveProgress = 0;
      }, 3000);
    }
  }

  private finishReceiveFile(force: boolean) {
    const incoming = this.incomingFile;
    if (!incoming) {
      return;
    }
    try {
      fs.closeSync(incoming.fd);
    } catch (err) {
      console.error('关闭文件失败:', err);
    }
    if (force) {
      this.addSysMsg(`文件接收中断: ${incoming.name}`);
    }
    this.incomingFile = null;
  }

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
      if (this.recvBuffer.length < frameLen) {
        break;
      }
      const payload = this.recvBuffer.slice(this.frameHeaderSize, frameLen);
      this.recvBuffer = this.recvBuffer.slice(frameLen);
      this.handleFrame(type, payload);
    }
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

  private handleFrame(type: number, payload: Uint8Array) {
    if (type === this.frameTypeFile) {
      if (this.incomingFile) {
        this.appendFileChunk(payload);
      }
      return;
    }
    if (type !== this.frameTypeJson) {
      return;
    }
    this.handleJsonPayload(payload);
  }

  private handleJsonPayload(payload: Uint8Array) {
    const decoder = new util.TextDecoder('utf-8');
    const text = decoder.decode(payload);
    let parsed: MsgData | FileMeta;
    try {
      parsed = JSON.parse(text);
    } catch (error) {
      console.error('消息解析失败:', error);
      return;
    }

    if (this.isFileMeta(parsed as object)) {
      this.startReceiveFile(parsed as FileMeta);
      return;
    }

    const msg = parsed as MsgData;
    const newMsg: MsgData = {
      type: msg.type,
      content: msg.content,
      sender: msg.sender,
      time: msg.time,
      isMine: msg.sender === this.name,
      linkUrl: msg.linkUrl
    };
    if (newMsg.type === MsgType.TEXT && newMsg.content) {
      const links = this.extractLinks(newMsg.content);
      if (links.length > 0) {
        newMsg.type = MsgType.LINK;
        newMsg.linkUrl = links[0];
      }
    }
    if (newMsg.type === MsgType.LINK && !newMsg.linkUrl && newMsg.content) {
      const links = this.extractLinks(newMsg.content);
      if (links.length > 0) {
        newMsg.linkUrl = links[0];
      }
    }

    this.msgs = [...this.msgs, newMsg];

    if (newMsg.type === MsgType.LINK && newMsg.linkUrl) {
      this.fetchLinkPreview(newMsg.linkUrl, true);
    }
  }

  addSysMsg(content: string) {
    const sysMsg: MsgData = {
      type: MsgType.SYSTEM,
      content: content,
      sender: '系统',
      time: Date.now(),
      isMine: false
    };
    this.msgs = [...this.msgs, sysMsg];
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

  private sendFrame(type: number, payload: Uint8Array, cb?: (err: BusinessError) => void) {
    const frame = this.packFrame(type, payload);
    this.client.send({ data: frame.buffer }, (err: BusinessError) => {
      if (cb) {
        cb(err);
      }
    });
  }

  private sendJson(obj: object, cb?: (err: BusinessError) => void) {
    const encoder: util.TextEncoder = new util.TextEncoder();
    const payload = encoder.encode(JSON.stringify(obj));
    this.sendFrame(this.frameTypeJson, payload, cb);
  }

  sendMsg() {
    if (!this.text.trim()) {
      return;
    }

    const links = this.extractLinks(this.text);
    const msgType = links.length > 0 ? MsgType.LINK : MsgType.TEXT;
    const linkUrl = links.length > 0 ? links[0] : undefined;

    const msg: MsgData = {
      type: msgType,
      content: this.text,
      sender: this.name,
      time: Date.now(),
      isMine: true,
      linkUrl: linkUrl
    };

    this.sendJson(msg, (err: BusinessError) => {
      if (err) {
        this.sendResult = '发送失败';
        setTimeout(() => {
          this.sendResult = '';
        }, 3000);
        return;
      }
      this.msgs = [...this.msgs, msg];
      this.text = '';
      this.sendResult = '发送成功';
      setTimeout(() => {
        this.sendResult = '';
      }, 3000);

      if (linkUrl) {
        this.fetchLinkPreview(linkUrl, true);
      }
    });
  }

  extractLinks(text: string): string[] {
    const matches = text.match(this.linkUrlPattern);
    if (!matches) {
      const trimmed = text.trim();
      if (trimmed && !trimmed.includes(' ') && trimmed.includes('.')) {
        return [this.normalizeLink(trimmed)].filter((link) => link);
      }
      return [];
    }
    return matches.map((link) => this.normalizeLink(link)).filter((link) => link);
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

  private decodeHtmlResult(result: HttpResult | undefined): string {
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
    if (!normalized) {
      return;
    }
    if (this.isLoadingLink) {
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
            const html = this.decodeHtmlResult(data.result as HttpResult);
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

  downloadAndSend() {
    const url = this.httpUrl.trim();
    if (!url) {
      this.downloadStatus = '请输入下载地址';
      return;
    }

    this.downloadStatus = '下载中...';
    this.downloadProgress = 0;

    const httpRequest = http.createHttp();
    httpRequest.request(url, {
      method: http.RequestMethod.GET
    }, (err: BusinessError, data) => {
      if (err) {
        console.error('下载失败:', err);
        this.downloadStatus = '下载失败';
        httpRequest.destroy();
        return;
      }
      if (data.responseCode && data.responseCode !== 200) {
        this.downloadStatus = `HTTP错误: ${data.responseCode}`;
        httpRequest.destroy();
        return;
      }

      const buffer = this.normalizeToBuffer(data.result as HttpResult);
      if (!buffer || buffer.byteLength === 0) {
        this.downloadStatus = '下载内容为空';
        httpRequest.destroy();
        return;
      }

      const fileName = this.extractFileName(url);
      const savePath = this.buildSavePath(fileName);

      try {
        const file = fs.openSync(savePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);
        fs.writeSync(file.fd, buffer);
        fs.closeSync(file);
      } catch (e) {
        console.error('保存文件失败:', e);
        this.downloadStatus = '保存文件失败';
        httpRequest.destroy();
        return;
      }

      this.fileName = fileName;
      this.fileSize = buffer.byteLength;
      this.downloadProgress = 100;
      this.downloadStatus = `已下载: ${fileName}`;
      httpRequest.destroy();
      this.sendFileBuffer(buffer, fileName, buffer.byteLength, savePath);
    });
  }

  private async selectTextFile(): Promise<void> {
    const options = new picker.DocumentSelectOptions();
    options.fileSuffixFilters = ['.txt', '.md', '.json', '.xml', '.html', '.css', '.js'];
    options.maxSelectNumber = 1;
    try {
      const pickerView = new picker.DocumentViewPicker();
      const uris: string[] = await pickerView.select(options);
      if (!uris || uris.length === 0) {
        return;
      }
      this.applySelectedFile(uris[0]);
    } catch (err) {
      console.error('选择文本文件失败:', err);
      this.uploadStatus = '选择文件失败';
    }
  }

  private async selectImageFile(): Promise<void> {
    const options = new picker.DocumentSelectOptions();
    options.fileSuffixFilters = ['.png', '.jpg', '.jpeg', '.gif', '.bmp', '.webp'];
    options.maxSelectNumber = 1;
    try {
      const pickerView = new picker.DocumentViewPicker();
      const uris: string[] = await pickerView.select(options);
      if (!uris || uris.length === 0) {
        return;
      }
      this.applySelectedFile(uris[0]);
    } catch (err) {
      console.error('选择图片失败:', err);
      this.uploadStatus = '选择图片失败';
    }
  }

  private normalizePath(input: string): string {
    if (input.startsWith('file://')) {
      return input.replace('file://', '');
    }
    return input;
  }

  private openReadableFile(pathOrUri: string): FileReadInfo | null {
    const normalized = this.normalizePath(pathOrUri);
    const candidates = normalized === pathOrUri ? [pathOrUri] : [pathOrUri, normalized];
    for (let i = 0; i < candidates.length; i++) {
      const candidate = candidates[i];
      try {
        const file = fs.openSync(candidate, fs.OpenMode.READ_ONLY);
        const stat = fs.statSync(file.fd);
        const info: FileReadInfo = { fd: file.fd, size: stat.size, path: candidate };
        return info;
      } catch (err) {
        console.error('打开文件失败:', err);
      }
    }
    return null;
  }

  private applySelectedFile(uri: string): void {
    const fileName = this.extractNameFromUri(uri);
    const fileInfo = this.openReadableFile(uri);
    if (!fileInfo) {
      this.uploadStatus = '无法读取文件';
      return;
    }
    let fileSize = fileInfo.size;
    if (!(fileSize > 0)) {
      this.uploadStatus = '文件为空';
    }
    try {
      fs.closeSync(fileInfo.fd);
    } catch (err) {
      console.error('关闭文件失败:', err);
    }
    this.selectedFileName = fileName;
    this.selectedFilePath = fileInfo.path;
    this.selectedFileSize = fileSize;
  }

  private extractNameFromUri(uri: string): string {
    const cleanUri = uri.split('?')[0].split('#')[0];
    const parts = cleanUri.split('/');
    const rawName = parts[parts.length - 1] || 'file';
    try {
      return decodeURIComponent(rawName);
    } catch {
      return rawName;
    }
  }

  private uploadLocalFile(): void {
    if (this.isUploadingFile) {
      return;
    }
    if (!this.selectedFilePath) {
      this.uploadStatus = '请先选择文件';
      return;
    }
    const fileInfo = this.openReadableFile(this.selectedFilePath);
    if (!fileInfo) {
      this.uploadStatus = '读取文件失败';
      return;
    }
    if (!(fileInfo.size > 0)) {
      try {
        fs.closeSync(fileInfo.fd);
      } catch (err) {
        console.error('关闭文件失败:', err);
      }
      this.uploadStatus = '文件为空';
      return;
    }
    let buffer: ArrayBuffer;
    try {
      const temp = new ArrayBuffer(fileInfo.size);
      const readLen = fs.readSync(fileInfo.fd, temp);
      fs.closeSync(fileInfo.fd);
      buffer = temp.slice(0, readLen);
    } catch (err) {
      console.error('读取文件失败:', err);
      this.uploadStatus = '读取文件失败';
      return;
    }
    this.selectedFileSize = fileInfo.size;
    this.isUploadingFile = true;
    const name = this.selectedFileName || this.extractNameFromUri(this.selectedFilePath);
    this.selectedFilePath = fileInfo.path;
    this.sendFileBuffer(buffer, name, buffer.byteLength, fileInfo.path);
  }

  private cancelFileSelection(): void {
    if (this.isUploadingFile) {
      return;
    }
    this.selectedFileName = '';
    this.selectedFileSize = 0;
    this.selectedFilePath = '';
    this.uploadStatus = '';
    this.uploadProgress = 0;
  }

  private normalizeToBuffer(result: HttpResult): ArrayBuffer | undefined {
    if (result instanceof ArrayBuffer) {
      return result;
    }
    if (result instanceof Uint8Array) {
      return result.buffer.slice(result.byteOffset, result.byteOffset + result.byteLength);
    }
    if (typeof result === 'string') {
      const encoder: util.TextEncoder = new util.TextEncoder();
      return encoder.encode(result).buffer;
    }
    return undefined;
  }

  private buildTextPreviewFromBuffer(buffer: ArrayBuffer, name: string): string {
    if (!this.isTxtFile(name)) {
      return '';
    }
    const maxBytes = Math.min(buffer.byteLength, this.previewMaxBytes);
    if (maxBytes <= 0) {
      return '';
    }
    const decoder = new util.TextDecoder('utf-8');
    const content = decoder.decode(new Uint8Array(buffer.slice(0, maxBytes)));
    return this.truncateFileText(content);
  }

  private sendFileBuffer(buffer: ArrayBuffer, name: string, size: number, path?: string) {
    if (this.status !== '已连接') {
      this.uploadStatus = '未连接服务器';
      return;
    }
    if (!(size > 0)) {
      this.uploadStatus = '文件为空';
      return;
    }

    this.uploadStatus = '准备发送...';
    this.uploadProgress = 0;

    const meta: FileMeta = {
      type: 'file_meta',
      name,
      size,
      sender: this.name,
      time: Date.now()
    };

    const textPreview = this.buildTextPreviewFromBuffer(buffer, name);
    this.sendJson(meta, (err: BusinessError) => {
      if (err) {
        this.uploadStatus = '发送文件信息失败';
        return;
      }
      this.uploadStatus = '发送中...';
      this.sendFileChunk(buffer, 0, size, name, path, textPreview);
    });
  }

  private sendFileChunk(
    buffer: ArrayBuffer,
    offset: number,
    total: number,
    name?: string,
    path?: string,
    textPreview?: string
  ) {
    if (!(total > 0)) {
      this.uploadStatus = '文件为空';
      return;
    }
    const end = Math.min(offset + this.chunkSize, total);
    if (end <= offset) {
      this.uploadStatus = '文件为空';
      return;
    }
    const chunk = new Uint8Array(buffer.slice(offset, end));

    this.sendFrame(this.frameTypeFile, chunk, (err: BusinessError) => {
      if (err) {
        console.error('发送文件失败:', err);
        this.uploadStatus = '发送失败';
        return;
      }
      const percent = Math.floor((end / total) * 100);
      this.uploadProgress = Math.min(100, percent);
      if (end >= total) {
        this.uploadStatus = '发送完成';
        this.isUploadingFile = false;

        // 添加文件上传成功的系统消息
        const fileName = name || this.selectedFileName || '文件';
        const fileSize = formatFileSize(total);
        this.addSysMsg(`文件上传成功: ${fileName} (${fileSize})`);

        const storedPath = path || this.selectedFilePath;
        const fileText = textPreview || this.buildFileTextPreview(storedPath, fileName);
        const fileMsg: MsgData = {
          type: MsgType.FILE,
          content: fileName,
          sender: this.name,
          time: Date.now(),
          isMine: true,
          fileName: fileName,
          fileSize: total,
          filePath: storedPath,
          fileIsImage: this.isImageFile(fileName),
          fileText: fileText
        };
        this.msgs = [...this.msgs, fileMsg];
        if (storedPath) {
          const entry: FileEntry = {
            name: fileName,
            path: storedPath,
            size: total,
            time: Date.now()
          };
          this.uploadedFiles = [entry, ...this.uploadedFiles];
        }

        // 清空选择状态
        this.selectedFileName = '';
        this.selectedFileSize = 0;
        this.selectedFilePath = '';

        return;
      }
      this.sendFileChunk(buffer, end, total, name, path, textPreview);
    });
  }

  private extractFileName(url: string): string {
    const cleanUrl = url.split('?')[0];
    const parts = cleanUrl.split('/');
    const rawName = parts[parts.length - 1] || 'download.bin';
    return rawName || 'download.bin';
  }

  private buildSavePath(name: string): string {
    const baseDir = APP_FILES_DIR || '/data/storage/el2/base/haps/entry/files';
    const safeName = name.replace(/[\\/]/g, '_');
    return `${baseDir}/tcp_down_${Date.now()}_${safeName}`;
  }

  private isTxtFile(name: string): boolean {
    const lower = name.toLowerCase();
    return lower.endsWith('.txt') || lower.endsWith('.md') || lower.endsWith('.json')
      || lower.endsWith('.xml') || lower.endsWith('.html') || lower.endsWith('.css')
      || lower.endsWith('.js');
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
      const content = this.readTextFile(this.normalizePath(path));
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

  addEmoji(emoji: string) {
    this.text += emoji;
    this.showEmojis = false;
  }

  build() {
    Stack() {
      Column() {
        ChatHeader({
          status: this.status,
          name: this.name,
          isConnected: this.status === '已连接',
          actions: new ChatHeaderActions(
            (): void => {
              this.manualReconnect();
            },
            (): void => {
              this.logout();
            }
          )
        })

        MessageList({
          msgs: this.msgs,
          actions: new MessageListActions(
            (url: string): void => {
              this.openLinkInWeb(url);
            },
            (path: string): void => {
              this.openChatImagePreview(path);
            }
          )
        })
        FileTransferPanel({
          showFilePanel: $showFilePanel,
          filePanelMode: $filePanelMode,
          httpUrl: $httpUrl,
          fileName: this.fileName,
          fileSize: this.fileSize,
          downloadStatus: this.downloadStatus,
          downloadProgress: this.downloadProgress,
          uploadStatus: this.uploadStatus,
          uploadProgress: this.uploadProgress,
          receiveStatus: this.receiveStatus,
          receiveProgress: this.receiveProgress,
          selectedFileName: this.selectedFileName,
          selectedFileSize: this.selectedFileSize,
          isUploadingFile: this.isUploadingFile,
          actions: new FileTransferActions(
            (): void => {
              this.downloadAndSend();
            },
            (): void => {
              void this.selectTextFile();
            },
            (): void => {
              void this.selectImageFile();
            },
            (): void => {
              void this.uploadLocalFile();
            },
            (): void => {
              this.cancelFileSelection();
            }
          )
        })

        FileListsPanel({
          uploadedFiles: this.uploadedFiles,
          downloadedFiles: this.downloadedFiles,
          showUploaded: $showUploadedFiles
        })

        EmojiPanel({
          show: this.showEmojis,
          emojis: this.emojis,
          actions: new EmojiPanelActions((emoji: string): void => this.addEmoji(emoji))
        })

        InputBar({
          text: this.text,
          actions: new InputBarActions(
            (text: string): void => {
              this.text = text;
            },
            (): void => {
              this.sendMsg();
            },
            (): void => {
              this.showEmojis = !this.showEmojis;
            },
            (): void => {
              const nextShow = !this.showFilePanel;
              this.showFilePanel = nextShow;
              if (nextShow) {
                this.showEmojis = false;
                if (!this.filePanelMode) {
                  this.filePanelMode = 'http';
                }
              }
            }
          )
        })

        Text(this.sendResult)
          .fontColor(this.sendResult === '发送成功' ? '#00FF00' : '#FF0000')
          .fontSize(12)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding(5)
      }
      .width('100%')
      .height('100%')

      if (this.showChatImagePreview && this.chatImagePreviewSrc) {
        Stack() {
          Column() {
            Row() {
              Text('\u56fe\u7247\u9884\u89c8')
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
                  Text('\u9000\u51fa\u9884\u89c8')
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
                  Text('\u9000\u51fa\u9884\u89c8')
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
  }
}
