import { BusinessError } from '@kit.BasicServicesKit';
import { socket } from '@kit.NetworkKit';
import router from '@ohos.router';

@Entry
@Component
struct LoginPage {
  @State username: string = '';
  @State password: string = '';
  @State serverAddress: string = '127.0.0.1';
  @State serverPort: string = '8080';
  @State isLoading: boolean = false;
  @State errorMsg: string = '';
  @State isPasswordVisible: boolean = false;
  private client: socket.TCPSocket = socket.constructTCPSocketInstance();
  private connectTimeoutId: number = 0;
  private readonly connectTimeoutMs: number = 5000;
  private isNavigating: boolean = false;

  aboutToDisappear() {
    this.clearConnectTimeout();
    this.client.close();
  }

  showError(message: string) {
    this.errorMsg = message;
    setTimeout(() => {
      this.errorMsg = '';
    }, 3000);
  }

  private clearConnectTimeout() {
    if (this.connectTimeoutId) {
      clearTimeout(this.connectTimeoutId);
      this.connectTimeoutId = 0;
    }
  }

  private startConnectTimeout() {
    this.clearConnectTimeout();
    this.connectTimeoutId = setTimeout(() => {
      if (!this.isLoading) {
        return;
      }
      this.isLoading = false;
      this.showError('连接超时，请确认服务端已启动');
      try {
        this.client.close();
      } catch (err) {
        console.error('关闭连接失败:', err);
      }
    }, this.connectTimeoutMs);
  }

  async login() {
    this.clearConnectTimeout();
    if (!this.username.trim()) {
      this.showError('请输入用户名');
      return;
    }

    if (!this.password.trim()) {
      this.showError('请输入密码');
      return;
    }

    if (!this.serverAddress.trim()) {
      this.showError('请输入服务器地址');
      return;
    }

    const port = parseInt(this.serverPort, 10);
    if (isNaN(port) || port < 1 || port > 65535) {
      this.showError('请输入有效的端口号（1-65535）');
      return;
    }

    // 固定的账号密码验证（用于演示）
    const validUsers: Map<string, string> = new Map<string, string>([
      ['admin', '123456'],
      ['user1', 'abc123'],
      ['user2', 'pass456'],
      ['guest', 'guest']
    ]);
    const expectedPassword = validUsers.get(this.username);

    if (!expectedPassword || expectedPassword !== this.password) {
      this.showError('用户名或密码错误，请使用预置账号登录');
      return;
    }

    this.isLoading = true;
    this.errorMsg = '';
    this.isNavigating = false;

    try {
      this.client.close();
      this.client = socket.constructTCPSocketInstance();

      this.client.on('connect', () => {
        this.clearConnectTimeout();
        this.isLoading = false;
        this.isNavigating = true;
        try {
          this.client.close();
        } catch (err) {
          console.error('关闭连接失败:', err);
        }

        router.replaceUrl({
          url: 'pages/chat',
          params: {
            username: this.username,
            serverAddress: this.serverAddress,
            serverPort: port
          }
        });
      });

      this.client.on('close', () => {
        if (this.isNavigating) {
          return;
        }
        this.clearConnectTimeout();
        this.isLoading = false;
        this.showError('连接已关闭，请重试');
      });

      this.client.on('error', (err: BusinessError) => {
        this.clearConnectTimeout();
        this.isLoading = false;
        console.error('连接错误:', err);
        this.showError(`连接失败：${err.message || '未知错误'}`);
      });

      this.client.bind({ address: '0.0.0.0', port: 0 }, (bindErr: BusinessError) => {
        if (bindErr) {
          this.clearConnectTimeout();
          this.isLoading = false;
          this.showError('网络绑定失败，请检查网络');
          return;
        }

        const server: socket.NetAddress = {
          address: this.serverAddress,
          port: port
        };
        this.client.connect({ address: server });
        this.startConnectTimeout();
      });

    } catch (err) {
      this.clearConnectTimeout();
      this.isLoading = false;
      this.showError('连接异常，请重试');
      console.error('登录异常:', err);
    }
  }

  @Builder
  inputField(icon: string, placeholder: string, value: string, onChange: (text: string) => void,
    isPassword: boolean = false) {
    Row() {
      Text(icon)
        .fontSize(20)
        .margin({ right: 12 })
        .width(24)

      if (isPassword) {
        TextInput({ placeholder, text: value })
          .type(InputType.Password)
          .showPasswordIcon(true)
          .onChange(onChange)
          .layoutWeight(1)
          .height(48)
          .backgroundColor('#FFFFFF')
          .border({ width: 0 })
          .placeholderColor('#999999')
      } else {
        TextInput({ placeholder, text: value })
          .onChange(onChange)
          .layoutWeight(1)
          .height(48)
          .backgroundColor('#FFFFFF')
          .border({ width: 0 })
          .placeholderColor('#999999')
      }
    }
    .width('100%')
    .height(48)
    .padding({ left: 16, right: 16 })
    .backgroundColor('#FFFFFF')
    .borderRadius(8)
    .border({ width: 1, color: '#E0E0E0' })
  }

  build() {
    Column() {
      Stack() {
        Column() {
          Text('欢迎来到聊天室')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .margin({ bottom: 8 })

          Text('与朋友即时畅聊')
            .fontSize(16)
            .fontColor('rgba(255, 255, 255, 0.9)')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('30%')
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [
          [0x667eea, 0.0],
          [0x764ba2, 1.0]
        ]
      })

      Column() {
        Text('登录')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')
          .margin({ bottom: 30 })
        Row() {
          this.inputField('\uD83D\uDC64', '请输入用户名', this.username, (text) => {
            this.username = text;
            this.errorMsg = '';
          })
        }
        .margin({ bottom: 16 })

        Row() {
          this.inputField('\uD83D\uDD12', '请输入密码', this.password, (text) => {
            this.password = text;
            this.errorMsg = '';
          }, true)
        }
        .margin({ bottom: 16 })

        Row() {
          Text('服务器地址')
            .fontSize(14)
            .fontColor('#666666')
            .margin({ right: 8 })
          TextInput({ placeholder: '127.0.0.1', text: this.serverAddress })
            .onChange((text) => {
              this.serverAddress = text;
              this.errorMsg = '';
            })
            .layoutWeight(1)
            .height(40)
            .padding({ left: 12, right: 12 })
            .backgroundColor('#FFFFFF')
            .border({ width: 1, color: '#E0E0E0' })
            .borderRadius(8)
        }
        .width('100%')
        .margin({ bottom: 12 })

        Row() {
          Text('端口号')
            .fontSize(14)
            .fontColor('#666666')
            .margin({ right: 8 })
          TextInput({ placeholder: '8080', text: this.serverPort })
            .onChange((text) => {
              this.serverPort = text;
              this.errorMsg = '';
            })
            .width(100)
            .height(40)
            .padding({ left: 12, right: 12 })
            .backgroundColor('#FFFFFF')
            .border({ width: 1, color: '#E0E0E0' })
            .borderRadius(8)
        }
        .width('100%')
        .margin({ bottom: 20 })

        Button('登录')
          .width('100%')
          .height(50)
          .backgroundColor('#667eea')
          .borderRadius(8)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .onClick(() => {
            this.login();
          })
          .enabled(!this.isLoading)
          .opacity(this.isLoading ? 0.6 : 1.0)

        if (this.errorMsg) {
          Text(this.errorMsg)
            .fontSize(14)
            .fontColor('#FF3B30')
            .margin({ top: 12 })
            .textAlign(TextAlign.Center)
        }

        Row() {
          Text('演示账号：')
            .fontSize(14)
            .fontColor('#999999')
          Text('admin / 123456')
            .fontSize(14)
            .fontColor('#52C41A')
            .fontWeight(FontWeight.Medium)
        }
        .margin({ top: 20 })
      }
      .width('100%')
      .padding({
        left: 24,
        right: 24,
        top: 40,
        bottom: 40
      })
      .backgroundColor('#FFFFFF')
      .borderRadius({ topLeft: 24, topRight: 24 })

      Stack() {
        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .color('#FFFFFF')
              .width(40)
              .height(40)

            Text('正在连接服务器...')
              .fontSize(14)
              .fontColor('#FFFFFF')
              .margin({ top: 60 })
          }
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('rgba(0, 0, 0, 0.5)')
      .visibility(this.isLoading ? Visibility.Visible : Visibility.None)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F7FA')
  }
}
