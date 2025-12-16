import SwiftUI

struct SearchBar: View {
    @Binding var text: String
    var onSubmit: (() -> Void)? = nil
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Theme.buttonText.opacity(0.7))
            
            TextField("Kitap ara...", text: $text)
                .foregroundColor(Theme.buttonText)
                .onChange(of: text) { newValue in
                    // Daha az istek için yalnızca boşluk tuşu basıldığında tetikle
                    if newValue.last == " " { onSubmit?() }
                }
                .onSubmit { onSubmit?() }
            
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Theme.buttonText.opacity(0.6))
                }
            }
        }
        .padding(12)
        .background(Theme.buttonBackground)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Theme.buttonBorder, lineWidth: 1)
        )
        .tint(Theme.accentColor)
    }
}

#Preview {
    SearchBar(text: .constant(""))
}
