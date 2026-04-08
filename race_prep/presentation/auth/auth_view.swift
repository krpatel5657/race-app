import SwiftUI

struct AuthView: View {
    @EnvironmentObject var auth_vm: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var is_sign_up = false
    @State private var show_password = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer()

                // Logo / wordmark
                VStack(spacing: 8) {
                    Image(systemName: "figure.run.circle.fill")
                        .resizable()
                        .frame(width: 72, height: 72)
                        .foregroundStyle(.accent)
                    Text("Race Prep")
                        .font(.largeTitle.bold())
                    Text("Your honest running coach")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 48)

                // Email / password form
                VStack(spacing: 16) {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        if show_password {
                            TextField("Password", text: $password)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        } else {
                            SecureField("Password", text: $password)
                        }
                        Button {
                            show_password.toggle()
                        } label: {
                            Image(systemName: show_password ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .textFieldStyle(.roundedBorder)

                    if let error = auth_vm.error {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        Task {
                            if is_sign_up {
                                await auth_vm.sign_up_with_email(email: email, password: password)
                            } else {
                                await auth_vm.sign_in_with_email(email: email, password: password)
                            }
                        }
                    } label: {
                        if auth_vm.is_loading {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text(is_sign_up ? "Create Account" : "Sign In")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(email.isEmpty || password.isEmpty || auth_vm.is_loading)
                }
                .padding(.horizontal, 32)

                // Divider
                HStack {
                    Rectangle().frame(height: 1).foregroundStyle(.separator)
                    Text("or").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 8)
                    Rectangle().frame(height: 1).foregroundStyle(.separator)
                }
                .padding(.vertical, 24)
                .padding(.horizontal, 32)

                // Google Sign-In
                Button {
                    Task { await auth_vm.sign_in_with_google() }
                } label: {
                    HStack(spacing: 10) {
                        Image("google_logo")   // add google_logo to Assets.xcassets
                            .resizable()
                            .frame(width: 20, height: 20)
                        Text("Continue with Google")
                            .font(.body.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                .padding(.horizontal, 32)

                Spacer()

                // Toggle sign-up / sign-in
                Button {
                    is_sign_up.toggle()
                    auth_vm.error = nil
                } label: {
                    Text(is_sign_up
                         ? "Already have an account? Sign in"
                         : "Don't have an account? Sign up")
                        .font(.footnote)
                        .foregroundStyle(.accent)
                }
                .padding(.bottom, 32)
            }
            .navigationBarHidden(true)
        }
    }
}
