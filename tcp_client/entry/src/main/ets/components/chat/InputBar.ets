import { InputBarActions } from './ChatTypes';

@Component
export struct InputBar {
  @Prop text: string = '';
  @Prop actions: InputBarActions = new InputBarActions();

  build() {
    Row({ space: 5 }) {
      Button() {
        Image($r('app.media.send_files'))
          .width(22)
          .height(22)
          .objectFit(ImageFit.Contain)
      }
      .onClick(() => {
        this.actions.onToggleFiles?.();
      })
      .width(44)
      .height(44)
      .padding(0)
      .backgroundColor('#F0F0F0')

      Button() {
        Text('\uD83D\uDE0A')
          .fontSize(20)
          .width('100%')
          .height('100%')
          .textAlign(TextAlign.Center)
          .lineHeight(44)
      }
      .onClick(() => {
        this.actions.onToggleEmojis?.();
      })
      .width(44)
      .height(44)
      .padding(0)
      .backgroundColor('#F0F0F0')

      TextInput({ text: this.text, placeholder: '请输入消息...' })
        .onChange(text => this.actions.onTextChange?.(text))
        .layoutWeight(1)
        .height(40)
        .padding(10)
        .backgroundColor('#FFFFFF')
        .border({ width: 1, color: '#DDDDDD' })
        .borderRadius(5)

      Button('发送')
        .onClick(() => {
          this.actions.onSend?.();
        })
        .width(60)
        .height(40)
        .backgroundColor('#07C160')
        .fontColor('#FFFFFF')
    }
    .width('100%')
    .padding(10)
    .backgroundColor('#F8F8F8')
  }
}
