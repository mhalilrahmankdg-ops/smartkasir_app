import 'produk.dart';

// Item belanjaan sementara di keranjang kasir (hanya di memori)
class CartItem {
  // Produk yang dipilih dari katalog
  final Produk produk;
  // Jumlah yang dibeli
  int kuantiti;

  CartItem({
    required this.produk,
    this.kuantiti = 1,
  });

  // Subtotal item = harga jual x jumlah
  double get subtotal => produk.hargaJual * kuantiti;

  // Tambah jumlah, tidak boleh melebihi stok fisik
  bool tambahKuantiti() {
    if (kuantiti < produk.stok) {
      kuantiti++;
      return true;
    }
    return false;
  }

  // Kurangi jumlah, minimal 1
  bool kurangiKuantiti() {
    if (kuantiti > 1) {
      kuantiti--;
      return true;
    }
    return false;
  }
}