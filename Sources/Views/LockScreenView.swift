import SwiftUI

struct LockScreenView: View {
    @EnvironmentObject var lockManager: AppLockManager

    private let limeAccent = Color(red: 132/255, green: 204/255, blue: 22/255)
    private let oledBackground = Color(red: 8/255, green: 9/255, blue: 13/255)

    var body: some View {
        ZStack {
            oledBackground.opacity(0.92).ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(limeAccent)

                Text("Re:ANIME Locked")
                    .font(.title2.bold())
                    .foregroundStyle(.white)

                if let error = lockManager.lastError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Button {
                    lockManager.authenticate()
                } label: {
                    Label("Unlock", systemImage: "faceid")
                        .font(.headline)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(limeAccent)
                        .foregroundStyle(.black)
                        .clipShape(Capsule())
                }
            }
        }
    }
}
