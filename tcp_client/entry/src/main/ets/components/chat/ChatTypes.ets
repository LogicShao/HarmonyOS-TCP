export enum MsgType {
  TEXT = 'text',
  SYSTEM = 'system',
  LINK = 'link',
  FILE = 'file'
}

export interface MsgData {
  type: MsgType;
  content: string;
  sender: string;
  time: number;
  isMine?: boolean;
  linkUrl?: string;
  fileName?: string;
  filePath?: string;
  fileSize?: number;
  fileIsImage?: boolean;
  fileText?: string;
}

export interface FileEntry {
  name: string;
  path: string;
  size: number;
  time: number;
}

export class ChatHeaderActions {
  onReconnect?: () => void;
  onLogout?: () => void;

  constructor(onReconnect?: () => void, onLogout?: () => void) {
    this.onReconnect = onReconnect;
    this.onLogout = onLogout;
  }
}

export class MessageListActions {
  onOpenLink?: (url: string) => void;
  onPreviewImage?: (path: string) => void;

  constructor(onOpenLink?: (url: string) => void, onPreviewImage?: (path: string) => void) {
    this.onOpenLink = onOpenLink;
    this.onPreviewImage = onPreviewImage;
  }
}

export class EmojiPanelActions {
  onSelect?: (emoji: string) => void;

  constructor(onSelect?: (emoji: string) => void) {
    this.onSelect = onSelect;
  }
}

export class FileTransferActions {
  onDownload?: () => void;
  onSelectTextFile?: () => void;
  onSelectImageFile?: () => void;
  onUploadLocal?: () => void;
  onCancelSelection?: () => void;

  constructor(
    onDownload?: () => void,
    onSelectTextFile?: () => void,
    onSelectImageFile?: () => void,
    onUploadLocal?: () => void,
    onCancelSelection?: () => void
  ) {
    this.onDownload = onDownload;
    this.onSelectTextFile = onSelectTextFile;
    this.onSelectImageFile = onSelectImageFile;
    this.onUploadLocal = onUploadLocal;
    this.onCancelSelection = onCancelSelection;
  }
}

export class InputBarActions {
  onTextChange?: (text: string) => void;
  onSend?: () => void;
  onToggleEmojis?: () => void;
  onToggleFiles?: () => void;

  constructor(
    onTextChange?: (text: string) => void,
    onSend?: () => void,
    onToggleEmojis?: () => void,
    onToggleFiles?: () => void
  ) {
    this.onTextChange = onTextChange;
    this.onSend = onSend;
    this.onToggleEmojis = onToggleEmojis;
    this.onToggleFiles = onToggleFiles;
  }
}

export function formatFileSize(bytes: number): string {
  if (bytes < 1024) {
    return `${bytes} 字节`;
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)} KB`;
  }
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}
