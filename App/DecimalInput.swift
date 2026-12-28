import SwiftUI
import TaktCore

struct DecimalInput: View {
    let title: String
    @Binding var value: Double
    @State var text = ""
    @FocusState var focus: Bool
    var body: some View {
        LabeledContent(title) {
            TextField(title,text:$text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .focused($focus)
                .onAppear { text = fmt(value) }
                .onChange(of:text) { _,input in
                    if let n = number(input) { value = n }
                }
                .onChange(of:value) { _,n in if !focus { text = fmt(n) } }
                .onChange(of:focus) { _,on in if !on { text = fmt(value) } }
        }
    }
}
