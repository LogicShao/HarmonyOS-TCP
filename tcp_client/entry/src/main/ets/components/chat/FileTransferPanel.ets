import { FileTransferActions, formatFileSize } from './ChatTypes';

@Component
export struct FileTransferPanel {
  @Link showFilePanel: boolean;
  @Link filePanelMode: string;
  @Link httpUrl: string;
  @Prop fileName: string = '';
  @Prop fileSize: number = 0;
  @Prop downloadStatus: string = '';
  @Prop downloadProgress: number = 0;
  @Prop uploadStatus: string = '';
  @Prop uploadProgress: number = 0;
  @Prop receiveStatus: string = '';
  @Prop receiveProgress: number = 0;
  @Prop selectedFileName: string = '';
  @Prop selectedFileSize: number = 0;
  @Prop isUploadingFile: boolean = false;
  @Prop actions: FileTransferActions = new FileTransferActions();

  build() {
    Column() {
      if (this.showFilePanel) {
        Column() {
          Row({ space: 8 }) {
            Button('HTTP下载')
              .onClick(() => {
                this.filePanelMode = 'http';
              })
              .layoutWeight(1)
              .height(32)
              .backgroundColor(this.filePanelMode === 'http' ? '#1677FF' : '#E6F4FF')
              .fontColor(this.filePanelMode === 'http' ? '#FFFFFF' : '#1677FF')
              .borderRadius(6)

            Button('本地上传')
              .onClick(() => {
                this.filePanelMode = 'local';
              })
              .layoutWeight(1)
              .height(32)
              .backgroundColor(this.filePanelMode === 'local' ? '#52C41A' : '#E8F5E9')
              .fontColor(this.filePanelMode === 'local' ? '#FFFFFF' : '#52C41A')
              .borderRadius(6)
          }
          .margin({ top: 8 })
        }
        .width('90%')
        .padding(10)
        .backgroundColor('#FFFFFF')
        .borderRadius(8)
        .margin({ left: 10, right: 10, bottom: 6 })
      }

      if (this.showFilePanel && this.filePanelMode === 'http') {
        Column() {
          Text('HTTP下载并发送')
            .fontSize(12)
            .fontColor('#666666')
            .margin({ bottom: 6 })
          Row({ space: 6 }) {
            TextInput({ text: this.httpUrl, placeholder: 'http://...' })
              .onChange(text => this.httpUrl = text)
              .layoutWeight(1)
              .height(36)
              .padding(8)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#DDDDDD' })
              .borderRadius(5)
            Button('下载并发送')
              .onClick(() => this.actions.onDownload?.())
              .height(36)
              .backgroundColor('#1677FF')
              .fontColor('#FFFFFF')
          }

          if (this.fileName) {
            Text(`文件: ${this.fileName} (${formatFileSize(this.fileSize)})`)
              .fontSize(12)
              .fontColor('#999999')
              .margin({ top: 6 })
          }
          if (this.downloadStatus) {
            Text(this.downloadStatus)
              .fontSize(12)
              .fontColor('#666666')
              .margin({ top: 4 })
          }
          if (this.downloadProgress > 0) {
            Progress({ value: this.downloadProgress, total: 100, type: ProgressType.Linear })
              .height(6)
              .margin({ top: 6 })
          }
          if (this.uploadStatus) {
            Text(this.uploadStatus)
              .fontSize(12)
              .fontColor('#666666')
              .margin({ top: 4 })
          }
          if (this.uploadProgress > 0) {
            Progress({ value: this.uploadProgress, total: 100, type: ProgressType.Linear })
              .height(6)
              .margin({ top: 6 })
          }
          if (this.receiveStatus) {
            Text(this.receiveStatus)
              .fontSize(12)
              .fontColor('#666666')
              .margin({ top: 4 })
          }
          if (this.receiveProgress > 0) {
            Progress({ value: this.receiveProgress, total: 100, type: ProgressType.Linear })
              .height(6)
              .margin({ top: 6 })
          }
        }
        .width('90%')
        .padding(10)
        .backgroundColor('#F1F7FF')
        .borderRadius(8)
        .margin({ left: 10, right: 10, bottom: 6 })
      }

      if (this.showFilePanel && this.filePanelMode === 'local') {
        Column() {
          Text('本地文件上传')
            .fontSize(12)
            .fontColor('#666666')
            .margin({ bottom: 6 })

          Row({ space: 6 }) {
            Button('选择文本文件')
              .onClick(() => this.actions.onSelectTextFile?.())
              .height(36)
              .backgroundColor('#52C41A')
              .fontColor('#FFFFFF')
              .layoutWeight(1)

            Button('选择图片')
              .onClick(() => this.actions.onSelectImageFile?.())
              .height(36)
              .backgroundColor('#1890FF')
              .fontColor('#FFFFFF')
              .layoutWeight(1)
          }
          .margin({ bottom: 8 })

          if (this.selectedFileName) {
            Row({ space: 8 }) {
              Text(`已选择: ${this.selectedFileName}`)
                .fontSize(12)
                .fontColor('#333333')
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Text(formatFileSize(this.selectedFileSize))
                .fontSize(11)
                .fontColor('#999999')
            }
            .width('100%')
            .margin({ bottom: 6 })

            Row({ space: 6 }) {
              Button('上传')
                .onClick(() => this.actions.onUploadLocal?.())
                .height(36)
                .backgroundColor('#07C160')
                .fontColor('#FFFFFF')
                .layoutWeight(1)
                .enabled(!this.isUploadingFile)

              Button('取消')
                .onClick(() => this.actions.onCancelSelection?.())
                .height(36)
                .backgroundColor('#FF4D4F')
                .fontColor('#FFFFFF')
                .layoutWeight(1)
            }
          }

          if (this.isUploadingFile) {
            Progress({ value: this.uploadProgress, total: 100, type: ProgressType.Linear })
              .height(6)
              .margin({ top: 8 })
          }
        }
        .width('90%')
        .padding(10)
        .backgroundColor('#F0FFF0')
        .borderRadius(8)
        .margin({ left: 10, right: 10, bottom: 6 })
      }
    }
    .width('100%')
  }
}
