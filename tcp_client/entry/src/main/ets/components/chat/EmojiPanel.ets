import { EmojiPanelActions } from './ChatTypes';

@Component
export struct EmojiPanel {
  @Prop show: boolean = false;
  @Prop emojis: string[] = [];
  @Prop actions: EmojiPanelActions = new EmojiPanelActions();

  build() {
    Column() {
      if (this.show) {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(this.emojis, (emoji: string) => {
            Text(emoji)
              .fontSize(28)
              .width(56)
              .height(56)
              .textAlign(TextAlign.Center)
              .lineHeight(56)
              .backgroundColor('#F7F7F7')
              .borderRadius(12)
              .margin(4)
              .onClick(() => this.actions.onSelect?.(emoji))
          })
        }
        .width('100%')
        .padding(10)
        .backgroundColor('#FFFFFF')
        .border({ width: 1, color: '#EEEEEE' })
      }
    }
    .width('100%')
  }
}
