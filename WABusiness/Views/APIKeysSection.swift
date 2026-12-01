import SwiftUI
import AppKit

// In-app editor for the keys that used to require hand-editing ~/.wabusiness.env.
// Saving writes that same file, then re-tests every provider so the status
// dots above update straight away.
struct APIKeysSection: View {
    struct Field: Identifiable {
        let key: String
        let label: String
        let placeholder: String
        var secret = true
        var id: String { key }
    }

    static let fields: [Field] = [
        Field(key: "OPENAI_API_KEY",     label: "OpenAI",          placeholder: "sk-proj-…"),
        Field(key: "GROQ_API_KEY",       label: "Groq",            placeholder: "gsk_…"),
        Field(key: "OPENROUTER_API_KEY", label: "OpenRouter",      placeholder: "sk-or-v1-…"),
        Field(key: "BEDROCK_API_KEY",    label: "Bedrock",         placeholder: "Bedrock API key"),
        Field(key: "BEDROCK_REGION",     label: "Bedrock region",  placeholder: "us-east-1", secret: false),
        Field(key: "ACCOUNT_ID",         label: "Cloudflare ID",   placeholder: "account id", secret: false),
        Field(key: "API_TOKEN",          label: "Cloudflare token", placeholder: "API token"),
        Field(key: "CURSOR_API_KEY",     label: "Cursor",          placeholder: "optional — cloud review"),
        Field(key: "GITHUB_TOKEN",       label: "GitHub",          placeholder: "optional — private repos"),
    ]

    @ObservedObject private var health = ProviderHealth.shared
    @State private var values: [String: String] = [:]
    @State private var saved: [String: String] = [:]
    @State private var revealed: Set<String> = []
    @State private var expanded = false
    @State private var message: (text: String, ok: Bool)?

    private var dirty: Bool {
        Self.fields.contains { (values[$0.key] ?? "") != (saved[$0.key] ?? "") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                    Text(expanded ? "Hide API keys" : "Edit API keys")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                }
                .foregroundColor(.spBlue)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 8) {
                    ForEach(Self.fields) { f in row(f) }
                }
                .padding(.top, 10)

                HStack(spacing: 10) {
                    Button(action: saveAndTest) {
                        Text("Save & test")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(dirty ? .black : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7)
                                .fill(dirty ? Color.spAmber : Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .disabled(!dirty || health.isChecking)

                    if health.isChecking {
                        ProgressView().controlSize(.small)
                    } else if let message {
                        Text(message.text)
                            .font(.system(size: 10.5))
                            .foregroundColor(message.ok ? .spGreen : .spRed)
                    }
                    Spacer()
                }
                .padding(.top, 12)

                Text("Saved to ~/.wabusiness.env on this Mac only. Leave a field empty to remove that key.")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .padding(.top, 6)
            }
        }
        .onAppear(perform: reload)
    }

    private func row(_ f: Field) -> some View {
        let binding = Binding(
            get: { values[f.key] ?? "" },
            set: { values[f.key] = $0; message = nil }
        )
        let show = !f.secret || revealed.contains(f.key)
        return HStack(spacing: 8) {
            Text(f.label)
                .font(.system(size: 11.5, weight: .medium))
                .frame(width: 104, alignment: .leading)
            Group {
                if show {
                    TextField(f.placeholder, text: binding)
                } else {
                    SecureField(f.placeholder, text: binding)
                }
            }
            .textFieldStyle(.plain)
            .font(.system(size: 11, design: .monospaced))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)))

            if f.secret {
                Button {
                    if revealed.contains(f.key) { revealed.remove(f.key) } else { revealed.insert(f.key) }
                } label: {
                    Image(systemName: show ? "eye.slash" : "eye")
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .frame(width: 16)
                }
                .buttonStyle(.plain)
                .help(show ? "Hide" : "Show")
            } else {
                Color.clear.frame(width: 16, height: 1)
            }
        }
    }

    private func reload() {
        var v: [String: String] = [:]
        for f in Self.fields { v[f.key] = EnvConfig.value(f.key) }
        values = v
        saved = v
    }

    private func saveAndTest() {
        var changes: [String: String] = [:]
        for f in Self.fields where (values[f.key] ?? "") != (saved[f.key] ?? "") {
            changes[f.key] = values[f.key] ?? ""
        }
        guard !changes.isEmpty else { return }
        guard EnvConfig.save(changes) else {
            message = ("Couldn't write ~/.wabusiness.env", false)
            return
        }
        reload()
        Task {
            await health.checkAll()
            message = ("Saved — status above is re-tested", true)
        }
    }
}
