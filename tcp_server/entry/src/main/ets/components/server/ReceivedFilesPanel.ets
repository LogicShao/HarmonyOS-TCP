import { FileEntry, PreviewActions } from './ServerTypes';

@Component
export struct ReceivedFilesPanel {
  @Prop files: FileEntry[] = [];
  @Prop actions: PreviewActions = new PreviewActions();

  build() {
    Column() {
      Text('已接收文件（点击预览）')
        .fontSize(12)
        .fontColor('#666666')
        .margin({ bottom: 6 })
      List({ space: 4 }) {
        ForEach(this.files, (item: FileEntry) => {
          ListItem() {
            Row() {
              Text(item.name)
                .fontSize(13)
                .fontColor('#1677FF')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`${item.size} bytes`)
                .fontSize(11)
                .fontColor('#999999')
            }
            .justifyContent(FlexAlign.SpaceBetween)
            .width('100%')
          }
          .onClick((): void => {
            this.actions.onPreview?.(item);
          })
        }, (item: FileEntry) => item.path)
      }
      .height(100)
      .width('100%')
    }
    .width('90%')
    .padding(10)
    .backgroundColor('#F6F6F6')
    .borderRadius(8)
    .margin({ left: 10, right: 10, bottom: 6 })
  }
}
