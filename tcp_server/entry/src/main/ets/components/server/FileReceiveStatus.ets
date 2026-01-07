@Component
export struct FileReceiveStatus {
  @Prop info: string = '';
  @Prop progress: number = 0;

  build() {
    Column() {
      Text(this.info)
        .fontSize(12)
        .fontColor('#666666')
        .margin({ bottom: 6 })
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .height(6)
        .width('100%')
    }
    .width('90%')
    .padding(10)
    .backgroundColor('#FFF7E6')
    .borderRadius(8)
    .margin({ left: 10, right: 10, bottom: 5 })
  }
}
