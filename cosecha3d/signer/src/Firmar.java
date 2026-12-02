import com.android.apksig.ApkSigner;
import com.android.apksig.ApkVerifier;
import java.io.File;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import java.util.List;

/** Firma un APK con v1 (JAR) y v2 usando apksig. Sustituye a apksigner, que
 *  solo se publica en el SDK de Google y aqui no hay forma de bajarlo. */
public class Firmar {
    public static void main(String[] a) throws Exception {
        File in = new File(a[0]), out = new File(a[1]), ks = new File(a[2]);
        char[] pass = a[3].toCharArray();
        String alias = a[4];
        KeyStore k = KeyStore.getInstance("JKS");
        try (java.io.FileInputStream f = new java.io.FileInputStream(ks)) { k.load(f, pass); }
        PrivateKey key = (PrivateKey) k.getKey(alias, pass);
        java.security.cert.Certificate[] ch = k.getCertificateChain(alias);
        List<X509Certificate> certs = new ArrayList<>();
        for (java.security.cert.Certificate c : ch) certs.add((X509Certificate) c);

        ApkSigner.SignerConfig cfg = new ApkSigner.SignerConfig.Builder("CERT", key, certs).build();
        List<ApkSigner.SignerConfig> cfgs = new ArrayList<>();
        cfgs.add(cfg);
        new ApkSigner.Builder(cfgs)
                .setInputApk(in).setOutputApk(out)
                .setMinSdkVersion(24)
                .setV1SigningEnabled(false)
                .setV2SigningEnabled(true)
                .build().sign();

        ApkVerifier.Result r = new ApkVerifier.Builder(out).setMinCheckedPlatformVersion(24).build().verify();
        System.out.println("verificado=" + r.isVerified() + " v1=" + r.isVerifiedUsingV1Scheme() + " v2=" + r.isVerifiedUsingV2Scheme());
        for (ApkVerifier.IssueWithParams e : r.getErrors()) System.out.println("ERROR " + e);
        if (!r.isVerified()) System.exit(1);
    }
}
