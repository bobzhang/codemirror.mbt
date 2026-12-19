///|
fn show(source : String) -> String {
  @syntax.render(source, @asciiarmor.mode().tokenizer().tokenize(source)[:])
}

///|
test "an armored key with headers, data and a mismatched end" {
  inspect(
    show(
      (
        #|-----BEGIN PGP PUBLIC KEY BLOCK-----
        #|Version: GnuPG v2
        #|Comment: hi
        #|
        #|mQENBFq2+/x=
        #| bad!
        #|-----END PGP SIGNATURE-----
        #|=QeX4
        #|-----END PGP PUBLIC KEY BLOCK-----
        #|trailing
        #|-----BEGIN PGP SIGNATURE-----
        #|iQEzBAEBCAAd
        #|-----END PGP SIGNATURE-----
      ),
    ),
    content=(
      #|1|[meta -----BEGIN PGP PUBLIC KEY BLOCK-----]
      #|2|[property Version][punctuation :] [string GnuPG v2]
      #|3|[property Comment][punctuation :] [string hi]
      #|4|
      #|5|mQENBFq2+/x=
      #|6| bad[invalid !]
      #|7|[invalid -----END PGP SIGNATURE-----]
      #|8|=QeX4
      #|9|[meta -----END PGP PUBLIC KEY BLOCK-----]
      #|10|[invalid trailing]
      #|11|[meta -----BEGIN PGP SIGNATURE-----]
      #|12|iQEzBAEBCAAd
      #|13|[meta -----END PGP SIGNATURE-----]
      #|
    ),
  )
}
