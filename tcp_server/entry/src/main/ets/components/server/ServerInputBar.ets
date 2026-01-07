import { InputActions } from './ServerTypes';

@Component
export struct ServerInputBar {
  @Prop text: string = '';
  @Prop placeholder: string = '服务端输入...';
  @Prop hint: string = '';
  @Prop hintSuccess: boolean = false;
  @Prop actions: InputActions = new InputActions();

  build() {
    Column() {
      Row({ space: 8 }) {
        TextInput({ text: this.text, placeholder: this.placeholder })
          .onChange((value: string): void => {
            this.actions.onTextChange?.(value);
          })
          .layoutWeight(1)
          .height(40)
          .padding(10)
          .backgroundColor('#FFFFFF')
          .border({ width: 1, color: '#DDDDDD' })
          .borderRadius(5)

        Button('发送')
          .onClick((): void => {
            this.actions.onSend?.();
          })
          .width(70)
          .height(40)
          .backgroundColor('#07C160')
          .fontColor('#FFFFFF')
      }
      .width('100%')

      if (this.hint) {
        Text(this.hint)
          .fontColor(this.hintSuccess ? '#00A870' : '#FF0000')
          .fontSize(12)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 6, bottom: 6 })
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, bottom: 6 })
    .backgroundColor('#F8F8F8')
  }
}
