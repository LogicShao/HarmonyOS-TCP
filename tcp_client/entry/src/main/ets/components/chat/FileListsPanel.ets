import { FileEntry, formatFileSize } from './ChatTypes';

@Component
export struct FileListsPanel {
  @Prop uploadedFiles: FileEntry[] = [];
  @Prop downloadedFiles: FileEntry[] = [];
  @Link showUploaded: boolean;

  build() {
    Column() {
      if (this.uploadedFiles.length > 0) {
        Column() {
          Row({ space: 8 }) {
            Text('已上传文件')
              .fontSize(12)
              .fontColor('#666666')
            Blank()
            Button(this.showUploaded ? '收起' : '展开')
              .onClick(() => this.showUploaded = !this.showUploaded)
              .height(24)
              .padding({ left: 8, right: 8 })
              .backgroundColor('#E0E0E0')
              .fontColor('#333333')
              .fontSize(11)
              .borderRadius(12)
          }
          .margin({ bottom: this.showUploaded ? 6 : 0 })
          if (this.showUploaded) {
            List({ space: 4 }) {
              ForEach(this.uploadedFiles, (item: FileEntry) => {
                ListItem() {
                  Row() {
                    Text(item.name)
                      .fontSize(13)
                      .fontColor('#52C41A')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(formatFileSize(item.size))
                      .fontSize(11)
                      .fontColor('#999999')
                  }
                  .justifyContent(FlexAlign.SpaceBetween)
                  .width('100%')
                }
              }, (item: FileEntry) => item.path)
            }
            .height(80)
            .width('100%')
          }
        }
        .width('90%')
        .padding(10)
        .backgroundColor('#F6FFED')
        .borderRadius(8)
        .margin({ left: 10, right: 10, bottom: 6 })
      }

      if (this.downloadedFiles.length > 0) {
        Column() {
          Text('已下载文件')
            .fontSize(12)
            .fontColor('#666666')
            .margin({ bottom: 6 })
          List({ space: 4 }) {
            ForEach(this.downloadedFiles, (item: FileEntry) => {
              ListItem() {
                Row() {
                  Text(item.name)
                    .fontSize(13)
                    .fontColor('#1677FF')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(formatFileSize(item.size))
                    .fontSize(11)
                    .fontColor('#999999')
                }
                .justifyContent(FlexAlign.SpaceBetween)
                .width('100%')
              }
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
    .width('100%')
  }
}
