import { FilePreviewActions } from './ServerTypes';

@Component
export struct FilePreviewPanel {
  @Prop name: string = '';
  @Prop content: string = '';
  @Prop hint: string = '';
  @Prop status: string = '';
  @Prop imageSrc: string = '';
  @Prop isImage: boolean = false;
  @Prop actions: FilePreviewActions = new FilePreviewActions();

  build() {
    Column() {
      Row({ space: 8 }) {
        Text(`预览: ${this.name}`)
          .fontSize(12)
          .fontColor('#666666')
          .layoutWeight(1)
        Button() {
          Text('复制')
            .fontSize(12)
            .fontColor('#FFFFFF')
            .maxLines(1)
        }
        .onClick((): void => {
          this.actions.onCopy?.();
        })
        .height(26)
        .padding({ left: 10, right: 10 })
        .backgroundColor('#1677FF')

        Button() {
          Text('关闭')
            .fontSize(12)
            .fontColor('#333333')
            .maxLines(1)
        }
        .onClick((): void => {
          this.actions.onClose?.();
        })
        .height(26)
        .padding({ left: 10, right: 10 })
        .backgroundColor('#E0E0E0')
      }

      if (this.status) {
        Text(this.status)
          .fontSize(11)
          .fontColor('#999999')
          .margin({ top: 4, bottom: 6 })
      }
      Scroll() {
        if (this.isImage) {
          Image(this.imageSrc)
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
        } else {
          Text(this.content || this.hint)
            .fontSize(12)
            .fontColor('#333333')
            .width('100%')
        }
      }
      .height(this.isImage ? 160 : 120)
      .margin({ top: this.status ? 0 : 6 })
      .width('100%')
    }
    .width('90%')
    .padding(10)
    .backgroundColor('#FFFFFF')
    .borderRadius(8)
    .margin({ left: 10, right: 10, bottom: 6 })
  }
}
