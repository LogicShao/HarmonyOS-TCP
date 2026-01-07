export interface GlobalThisWithAppDirs {
  APP_FILES_DIR?: string;
  APP_CACHE_DIR?: string;
}

export enum MsgType {
  TEXT = 'text',
  SYSTEM = 'system',
  FILE = 'file',
  LINK = 'link'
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

export interface FileMeta {
  type: 'file_meta';
  name: string;
  size: number;
  sender: string;
  time: number;
}

export interface IncomingFile {
  name: string;
  size: number;
  received: number;
  fd: number;
  path: string;
  sender: string;
  time: number;
}

export interface FileEntry {
  name: string;
  path: string;
  size: number;
  time: number;
}

export interface TypeCheck {
  type: string;
}

export class ToggleActions {
  onToggle?: () => void;

  constructor(onToggle?: () => void) {
    this.onToggle = onToggle;
  }
}

export class PreviewActions {
  onPreview?: (entry: FileEntry) => void;

  constructor(onPreview?: (entry: FileEntry) => void) {
    this.onPreview = onPreview;
  }
}

export class FilePreviewActions {
  onCopy?: () => void;
  onClose?: () => void;

  constructor(onCopy?: () => void, onClose?: () => void) {
    this.onCopy = onCopy;
    this.onClose = onClose;
  }
}

export class InputActions {
  onTextChange?: (value: string) => void;
  onSend?: () => void;

  constructor(onTextChange?: (value: string) => void, onSend?: () => void) {
    this.onTextChange = onTextChange;
    this.onSend = onSend;
  }
}

export class ServerMessageListActions {
  onPreviewImage?: (path: string) => void;
  onOpenLink?: (url: string) => void;

  constructor(onPreviewImage?: (path: string) => void, onOpenLink?: (url: string) => void) {
    this.onPreviewImage = onPreviewImage;
    this.onOpenLink = onOpenLink;
  }
}
