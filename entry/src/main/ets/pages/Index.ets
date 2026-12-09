@Entry
@Component
struct Index {
  @State message: string = 'Hello OpenHarmony 5.0.0';

  build() {
    Column() {
      Text(this.message)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
}
