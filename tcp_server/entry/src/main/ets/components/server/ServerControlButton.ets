import { ToggleActions } from './ServerTypes';

@Component
export struct ServerControlButton {
  @Prop isRunning: boolean = false;
  @Prop actions: ToggleActions = new ToggleActions();

  build() {
    Button(this.isRunning ? '停止服务' : '启动服务')
      .onClick((): void => {
        this.actions.onToggle?.();
      })
      .width('90%')
      .height(40)
      .backgroundColor(this.isRunning ? '#FF5500' : '#07C160')
      .margin(10)
  }
}
