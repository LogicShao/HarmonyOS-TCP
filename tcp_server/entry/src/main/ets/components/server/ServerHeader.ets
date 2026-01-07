@Component
export struct ServerHeader {
  @Prop status: string = '';
  @Prop clientCount: number = 0;
  @Prop isConnected: boolean = false;

  build() {
    Row({ space: 10 }) {
      Text('服务端聊天室')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)

      Text(`(${this.status})`)
        .fontSize(12)
        .fontColor(this.isConnected ? '#07C160' : '#FF0000')

      Text(`[${this.clientCount}个客户端]`)
        .fontSize(12)
        .fontColor('#1677FF')
    }
    .width('100%')
    .padding(10)
    .backgroundColor('#F8F8F8')
  }
}
