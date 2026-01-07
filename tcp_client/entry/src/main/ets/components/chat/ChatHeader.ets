import { ChatHeaderActions } from './ChatTypes';

@Component
export struct ChatHeader {
  @Prop status: string = '';
  @Prop name: string = '';
  @Prop isConnected: boolean = false;
  @Prop actions: ChatHeaderActions = new ChatHeaderActions();

  build() {
    Row({ space: 10 }) {
      Text('聊天')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)

      Text(`(${this.status})`)
        .fontSize(12)
        .fontColor(this.isConnected ? '#07C160' : '#FF0000')

      Button('重连')
        .onClick(() => {
          this.actions.onReconnect?.();
        })
        .height(28)
        .padding({ left: 10, right: 10 })
        .backgroundColor('#E0E0E0')
        .fontColor('#333333')
        .borderRadius(14)

      Blank()

      Button('退出')
        .onClick(() => {
          this.actions.onLogout?.();
        })
        .height(28)
        .padding({ left: 10, right: 10 })
        .backgroundColor('#FF4D4F')
        .fontColor('#FFFFFF')
        .borderRadius(14)

      Text(this.name)
        .fontSize(12)
        .fontColor('#666666')
        .padding({
          left: 8,
          right: 8,
          top: 4,
          bottom: 4
        })
        .backgroundColor('#F0F0F0')
        .borderRadius(12)
    }
    .width('100%')
    .padding(10)
    .backgroundColor('#F8F8F8')
  }
}
