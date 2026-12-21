// Herramienta de firma Ed25519 para las actualizaciones de Despierto.
//
//   firma genkey              → escribe una clave privada nueva (base64) en stdout
//   firma pubkey              → lee la clave privada de stdin y escribe la pública
//   firma sign <archivo>      → lee la clave privada de stdin y escribe la firma
//   firma verify <archivo> <firma-base64> <pública-base64>
//
// La clave privada nunca se pasa como argumento (se vería en `ps`): va por stdin.
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func readPrivateKey() -> Curve25519.Signing.PrivateKey {
    let input = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard let raw = Data(base64Encoded: input),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw)
    else { fail("Clave privada no válida en stdin") }
    return key
}

func readFile(_ path: String) -> Data {
    guard let data = FileManager.default.contents(atPath: path) else { fail("No se puede leer \(path)") }
    return data
}

let args = CommandLine.arguments.dropFirst()
switch (args.first, args.count) {
case ("genkey", 1):
    print(Curve25519.Signing.PrivateKey().rawRepresentation.base64EncodedString())
case ("pubkey", 1):
    print(readPrivateKey().publicKey.rawRepresentation.base64EncodedString())
case ("sign", 2):
    let key = readPrivateKey()
    let signature = try key.signature(for: readFile(args[args.startIndex + 1]))
    print(signature.base64EncodedString())
case ("verify", 4):
    let a = Array(args)
    guard let sig = Data(base64Encoded: a[2]), let pub = Data(base64Encoded: a[3]),
          let key = try? Curve25519.Signing.PublicKey(rawRepresentation: pub)
    else { fail("Firma o clave pública no válidas") }
    if key.isValidSignature(sig, for: readFile(a[1])) { print("OK") } else { fail("FIRMA INCORRECTA") }
default:
    fail("Uso: firma genkey | pubkey | sign <archivo> | verify <archivo> <firma> <pública>")
}
