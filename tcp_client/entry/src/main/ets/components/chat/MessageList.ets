import { formatFileSize, MessageListActions, MsgData, MsgType } from './ChatTypes';

@Component
export struct MessageList {
  @Prop msgs: MsgData[] = [];
  @Prop actions: MessageListActions = new MessageListActions();

  private buildImageSrc(path?: string): string {
    if (!path) {
      return '';
    }
    if (path.includes('://')) {
      return path;
    }
    return `file://${path}`;
  }

  @Builder
  private MsgItem(msg: MsgData) {
    if (msg.type === MsgType.SYSTEM) {
      Text(msg.content)
        .fontSize(12)
        .fontColor('#666666')
        .textAlign(TextAlign.Center)
        .margin({ top: 5, bottom: 5 })
        .width('100%')
    } else if (msg.type === MsgType.FILE) {
      Flex({ direction: FlexDirection.Column, alignItems: msg.isMine ? ItemAlign.End : ItemAlign.Start }) {
        if (!msg.isMine) {
          Text(msg.sender)
            .fontSize(12)
            .fontColor('#999999')
            .margin({ left: 10, bottom: 2 })
        }
        Column() {
          Text(msg.fileName || msg.content)
            .fontSize(13)
            .fontColor(msg.isMine ? '#FFFFFF' : '#000000')
          if (msg.fileSize) {
            Text(formatFileSize(msg.fileSize))
              .fontSize(11)
              .fontColor(msg.isMine ? '#E8FFE8' : '#666666')
              .margin({ top: 4 })
          }
          if (!msg.fileIsImage && msg.fileText) {
            Text(msg.fileText)
              .fontSize(12)
              .fontColor(msg.isMine ? '#E8FFE8' : '#333333')
              .padding(8)
              .margin({ top: 6 })
              .backgroundColor(msg.isMine ? 'rgba(255, 255, 255, 0.2)' : '#F6F6F6')
              .borderRadius(6)
              .maxLines(6)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          if (msg.fileIsImage && msg.filePath) {
            Image(this.buildImageSrc(msg.filePath))
              .width(200)
              .height(160)
              .margin({ top: 6 })
              .borderRadius(8)
              .objectFit(ImageFit.Contain)
              .onClick(() => {
                this.actions.onPreviewImage?.(msg.filePath!);
              })
          }
        }
        .padding(10)
        .backgroundColor(msg.isMine ? '#07C160' : '#FFFFFF')
        .borderRadius(10)
        .border({ width: msg.isMine ? 0 : 1, color: '#EEE' })
      }
      .width('100%')
      .margin({
        left: msg.isMine ? 0 : 10,
        right: msg.isMine ? 10 : 0,
        top: 5,
        bottom: 5
      })
    } else if (msg.type === MsgType.LINK && msg.linkUrl) {
      Flex({ direction: FlexDirection.Column, alignItems: msg.isMine ? ItemAlign.End : ItemAlign.Start }) {
        if (!msg.isMine) {
          Text(msg.sender)
            .fontSize(12)
            .fontColor('#999999')
            .margin({ left: 10, bottom: 2 })
        }
        Column() {
          Text(msg.content)
            .fontSize(14)
            .fontColor(msg.isMine ? '#FFFFFF' : '#000000')
          Text(`链接: ${msg.linkUrl}`)
            .fontSize(12)
            .fontColor('#1677FF')
            .padding({ left: 10, right: 10, bottom: 8 })
            .onClick(() => {
              this.actions.onOpenLink?.(msg.linkUrl!);
            })
        }
        .padding(10)
        .backgroundColor(msg.isMine ? '#07C160' : '#FFFFFF')
        .borderRadius(10)
        .border({ width: msg.isMine ? 0 : 1, color: '#EEE' })
      }
      .width('100%')
      .margin({
        left: msg.isMine ? 0 : 10,
        right: msg.isMine ? 10 : 0,
        top: 5,
        bottom: 5
      })
    } else {
      Flex({ direction: FlexDirection.Column, alignItems: msg.isMine ? ItemAlign.End : ItemAlign.Start }) {
        if (!msg.isMine) {
          Text(msg.sender)
            .fontSize(12)
            .fontColor('#999999')
            .margin({ left: 10, bottom: 2 })
        }
        Column() {
          Text(msg.content)
            .fontSize(14)
            .fontColor(msg.isMine ? '#FFFFFF' : '#000000')
        }
        .padding(10)
        .backgroundColor(msg.isMine ? '#07C160' : '#FFFFFF')
        .borderRadius(10)
        .border({
          width: msg.isMine ? 0 : 1,
          color: '#EEE'
        })
      }
      .width('100%')
      .margin({
        left: msg.isMine ? 0 : 10,
        right: msg.isMine ? 10 : 0,
        top: 5,
        bottom: 5
      })
    }
  }

  build() {
    Column() {
      List({ space: 5 }) {
        ForEach(this.msgs, (msg: MsgData) => {
          ListItem() {
            this.MsgItem(msg)
          }
        }, (item: MsgData, index: number) => `${item.time}_${item.sender}_${item.type}_${index}`)
      }
      .layoutWeight(1)
      .width('100%')
    }
    .layoutWeight(1)
    .width('100%')
    .backgroundColor('#F5F5F5')
  }
}
