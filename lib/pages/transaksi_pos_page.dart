import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/database_helper.dart';
import '../helpers/thermal_receipt_helper.dart';
import '../models/produk.dart';
import '../models/pelanggan.dart';
import '../models/cart_item.dart';
import '../models/transaksi.dart';

// Layar Transaksi Kasir POS: katalog, keranjang dinamis, pembayaran, struk
class TransaksiPosPage extends StatefulWidget {
  const TransaksiPosPage({super.key});

  @override
  State<TransaksiPosPage> createState() => _TransaksiPosPageState();
}

class _TransaksiPosPageState extends State<TransaksiPosPage> {
  // Format mata uang Rupiah
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // Sesi kasir aktif (dari SharedPreferences, diatur di Tab Toko)
  int _activeCashierId = 1;
  String _activeCashierName = 'Ahmad Kasir';

  // Daftar pelanggan (member) dan pelanggan yang dipilih untuk transaksi ini
  List<Pelanggan> _daftarPelanggan = [];
  int? _idPelangganTerpilih;

  Pelanggan? get _pelangganTerpilih {
    for (final p in _daftarPelanggan) {
      if (p.id == _idPelangganTerpilih) return p;
    }
    return null;
  }

  // Filter kategori dan pencarian
  int _kategoriTerpilih = 0;
  final List<String> _kategoriList = [
    'Semua',
    'Makanan',
    'Minuman',
    'Snack',
    'Dessert',
  ];
  final _searchController = TextEditingController();
  String _keywordPencarian = '';

  // Katalog produk dari SQLite
  late Future<List<Produk>> _produkFuture;

  // Keranjang belanja (di memori): kunci = id produk
  final Map<int, CartItem> _cart = {};

  int get _totalItemCart =>
      _cart.values.fold(0, (sum, item) => sum + item.kuantiti);
  double get _totalBelanjaCart =>
      _cart.values.fold(0.0, (sum, item) => sum + item.subtotal);

  @override
  void initState() {
    super.initState();
    _muatSesiKasirDanPelanggan();
    _muatKatalogProduk();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Baca kasir aktif (SharedPreferences) dan daftar pelanggan (SQLite)
  Future<void> _muatSesiKasirDanPelanggan() async {
    final prefs = await SharedPreferences.getInstance();
    final pelangganList = await DatabaseHelper.instance.getAllPelanggan();
    if (!mounted) return;
    setState(() {
      _activeCashierId = prefs.getInt('active_cashier_id') ?? 1;
      _activeCashierName =
          prefs.getString('active_cashier_name') ?? 'Ahmad Kasir';
      _daftarPelanggan = pelangganList;
    });
  }

  // Muat katalog produk (pakai pencarian atau filter kategori)
  void _muatKatalogProduk() {
    setState(() {
      if (_keywordPencarian.isNotEmpty) {
        _produkFuture = DatabaseHelper.instance.searchProduk(_keywordPencarian);
      } else {
        _produkFuture = DatabaseHelper.instance.getProdukByKategori(
          _kategoriList[_kategoriTerpilih],
        );
      }
    });
  }

  void _tampilPesan(String pesan, Color warna) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: warna,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  // Tambah produk ke keranjang (tidak boleh melebihi stok)
  void _tambahKeCart(Produk produk) {
    if (produk.stok <= 0) {
      _tampilPesan('Stok ${produk.nama} habis!', Colors.red.shade700);
      return;
    }

    setState(() {
      final item = _cart[produk.id!];
      if (item != null) {
        if (!item.tambahKuantiti()) {
          _tampilPesan(
            'Maksimal kuantiti ${produk.nama} sesuai sisa stok (${produk.stok})',
            Colors.orange.shade800,
          );
        }
      } else {
        _cart[produk.id!] = CartItem(produk: produk, kuantiti: 1);
      }
    });
  }

  // Kurangi kuantiti, atau hapus dari keranjang jika tinggal 1
  void _kurangiDariCart(int idProduk) {
    setState(() {
      final item = _cart[idProduk];
      if (item == null) return;
      if (item.kuantiti > 1) {
        item.kurangiKuantiti();
      } else {
        _cart.remove(idProduk);
      }
    });
  }

  void _hapusItemCart(int idProduk) {
    setState(() => _cart.remove(idProduk));
  }

  void _resetCart() {
    setState(() {
      _cart.clear();
      _idPelangganTerpilih = null;
    });
  }

  // ---------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------

  // Bilah kasir bertugas + pilihan pelanggan
  Widget _buildBarSesi() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: Colors.white,
      child: Row(
        children: [
          // Kasir aktif
          Expanded(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: const Color(0xFF1E3A8A).withValues(alpha: 0.1),
                  child: const Icon(
                    Icons.badge_outlined,
                    size: 18,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kasir Bertugas:',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                      Text(
                        _activeCashierName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E3A8A),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Dropdown pelanggan
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: _idPelangganTerpilih,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'Pelanggan Umum',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    ..._daftarPelanggan.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text(
                          '${p.namaPelanggan} (${p.kodePelanggan})',
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _idPelangganTerpilih = val);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Kotak pencarian produk
  Widget _buildPencarian() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Cari barang...',
          prefixIcon: const Icon(
            Icons.search,
            size: 20,
            color: Color(0xFF1E3A8A),
          ),
          suffixIcon: _keywordPencarian.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    _keywordPencarian = '';
                    _muatKatalogProduk();
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        onChanged: (val) {
          _keywordPencarian = val;
          _muatKatalogProduk();
        },
      ),
    );
  }

  // Chip filter kategori
  Widget _buildFilterKategori() {
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _kategoriList.length,
        itemBuilder: (context, index) {
          final isSelected = _kategoriTerpilih == index;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(_kategoriList[index]),
              selected: isSelected,
              selectedColor: const Color(0xFF1E3A8A),
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              onSelected: (selected) {
                if (selected) {
                  _kategoriTerpilih = index;
                  _searchController.clear();
                  _keywordPencarian = '';
                  _muatKatalogProduk();
                }
              },
            ),
          );
        },
      ),
    );
  }

  // Kartu satu produk di katalog kasir
  Widget _buildKartuProduk(Produk p) {
    final qtyDiCart = _cart[p.id]?.kuantiti ?? 0;
    final habis = p.stok <= 0;

    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: qtyDiCart > 0 ? const Color(0xFF1E3A8A) : Colors.transparent,
          width: qtyDiCart > 0 ? 1.5 : 0,
        ),
      ),
      child: InkWell(
        onTap: habis ? null : () => _tambahKeCart(p),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Badge kategori
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      p.kategori,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.blue.shade900,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  // Jumlah di keranjang
                  if (qtyDiCart > 0)
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: const Color(0xFF1E3A8A),
                      child: Text(
                        '$qtyDiCart',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                p.nama,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Text(
                _currency.format(p.hargaJual),
                style: const TextStyle(
                  color: Color(0xFF1E3A8A),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    habis ? Icons.cancel_outlined : Icons.inventory_2_outlined,
                    size: 12,
                    color: habis
                        ? Colors.red
                        : (p.stok <= 5 ? Colors.orange : Colors.green),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    habis ? 'Stok Habis' : 'Stok: ${p.stok}',
                    style: TextStyle(
                      fontSize: 10,
                      color: habis ? Colors.red : Colors.grey.shade700,
                      fontWeight: habis ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Grid katalog produk (FutureBuilder dari SQLite)
  Widget _buildKatalog() {
    return FutureBuilder<List<Produk>>(
      future: _produkFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
        }
        final produkList = snapshot.data ?? [];
        if (produkList.isEmpty) {
          return const Center(child: Text('Katalog barang kosong'));
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: 180,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: produkList.length,
          itemBuilder: (context, index) => _buildKartuProduk(produkList[index]),
        );
      },
    );
  }

  // Bilah keranjang di bagian bawah layar
  Widget _buildBarKeranjang() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_totalItemCart item dipilih',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                Text(
                  _currency.format(_totalBelanjaCart),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A8A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.shopping_cart_checkout, size: 20),
            label: const Text(
              'Bayar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: _tampilkanLembarKeranjang,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Transaksi Kasir POS'),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        actions: [
          if (_cart.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Kosongkan Keranjang',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Kosongkan Keranjang?'),
                    content: const Text(
                      'Seluruh barang belanjaan di keranjang akan dihapus.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _resetCart();
                        },
                        child: const Text(
                          'Kosongkan',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          _buildBarSesi(),
          _buildPencarian(),
          _buildFilterKategori(),
          const SizedBox(height: 8),
          Expanded(child: _buildKatalog()),
        ],
      ),
      bottomSheet: _cart.isEmpty ? null : _buildBarKeranjang(),
    );
  }

  // ---------------------------------------------------------------
  // LEMBAR KERANJANG (BOTTOM SHEET)
  // ---------------------------------------------------------------
  void _tampilkanLembarKeranjang() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 16,
                left: 16,
                right: 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Judul
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.shopping_cart_outlined,
                              color: Color(0xFF1E3A8A),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Keranjang Belanja ($_totalItemCart Item)',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                    const Divider(),

                    // Daftar item
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _cart.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = _cart.values.elementAt(index);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.produk.nama,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        '${_currency.format(item.produk.hargaJual)} x ${item.kuantiti}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      Text(
                                        _currency.format(item.subtotal),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1E3A8A),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Kurang, jumlah, tambah, hapus
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        color: Colors.red,
                                      ),
                                      onPressed: () {
                                        _kurangiDariCart(item.produk.id!);
                                        setModalState(() {});
                                        if (_cart.isEmpty) {
                                          Navigator.pop(sheetCtx);
                                        }
                                      },
                                    ),
                                    Text(
                                      '${item.kuantiti}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        color: Color(0xFF1E3A8A),
                                      ),
                                      onPressed: () {
                                        _tambahKeCart(item.produk);
                                        setModalState(() {});
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.grey,
                                        size: 20,
                                      ),
                                      tooltip: 'Hapus Item',
                                      onPressed: () {
                                        _hapusItemCart(item.produk.id!);
                                        setModalState(() {});
                                        if (_cart.isEmpty) {
                                          Navigator.pop(sheetCtx);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(),

                    // Total tagihan
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Tagihan Belanja:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _currency.format(_totalBelanjaCart),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E3A8A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Lanjut ke pembayaran
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          _tampilkanDialogPembayaran();
                        },
                        child: const Text(
                          'Lanjutkan Pembayaran',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------
  // DIALOG PEMBAYARAN
  // ---------------------------------------------------------------
  void _tampilkanDialogPembayaran() {
    final bayarController = TextEditingController();
    double nominalBayar = 0.0;
    String metodePembayaran = 'TUNAI';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final kembali = nominalBayar - _totalBelanjaCart;
            final isLunas = nominalBayar >= _totalBelanjaCart;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                'Pembayaran Transaksi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Total tagihan
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E3A8A).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Pembayaran:',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          Text(
                            _currency.format(_totalBelanjaCart),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E3A8A),
                            ),
                          ),
                          Text(
                            'Pelanggan: ${_pelangganTerpilih?.namaPelanggan ?? "Pelanggan Umum"}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Metode pembayaran
                    Row(
                      children: ['TUNAI', 'QRIS', 'TRANSFER'].map((metode) {
                        final isSel = metodePembayaran == metode;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ChoiceChip(
                              label: Text(
                                metode,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isSel ? Colors.white : Colors.black87,
                                ),
                              ),
                              selected: isSel,
                              selectedColor: const Color(0xFF1E3A8A),
                              onSelected: (val) {
                                if (val) {
                                  setDialogState(() {
                                    metodePembayaran = metode;
                                    // QRIS / TRANSFER dianggap bayar pas
                                    if (metode != 'TUNAI') {
                                      nominalBayar = _totalBelanjaCart;
                                      bayarController.text =
                                          _totalBelanjaCart.toInt().toString();
                                    }
                                  });
                                }
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),

                    // Nominal uang diterima (hanya angka)
                    TextField(
                      controller: bayarController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: 'Nominal Uang Diterima',
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onChanged: (val) {
                        final parsed = double.tryParse(val) ?? 0.0;
                        setDialogState(() => nominalBayar = parsed);
                      },
                    ),
                    const SizedBox(height: 8),

                    // Tombol pecahan cepat
                    Wrap(
                      spacing: 6,
                      children: [
                        ActionChip(
                          label: const Text(
                            'Uang Pas',
                            style: TextStyle(fontSize: 11),
                          ),
                          onPressed: () {
                            setDialogState(() {
                              nominalBayar = _totalBelanjaCart;
                              bayarController.text =
                                  _totalBelanjaCart.toInt().toString();
                            });
                          },
                        ),
                        ...[20000, 50000, 100000]
                            .where((n) => n >= _totalBelanjaCart)
                            .map((nom) {
                          return ActionChip(
                            label: Text(
                              _currency.format(nom),
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                nominalBayar = nom.toDouble();
                                bayarController.text = nom.toString();
                              });
                            },
                          );
                        }),
                      ],
                    ),
                    const Divider(height: 24),

                    // Kembalian
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Uang Kembalian:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          isLunas
                              ? _currency.format(kembali)
                              : 'Kurang ${_currency.format(kembali.abs())}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isLunas ? Colors.green.shade700 : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isLunas ? const Color(0xFF1E3A8A) : Colors.grey,
                  ),
                  onPressed: !isLunas
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          await _eksekusiSimpanTransaksi(
                            nominalBayar,
                            kembali,
                            metodePembayaran,
                          );
                        },
                  child: const Text(
                    'Selesaikan Transaksi',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------
  // SIMPAN TRANSAKSI + STRUK
  // ---------------------------------------------------------------
  Future<void> _eksekusiSimpanTransaksi(
    double nominalBayar,
    double kembali,
    String metode,
  ) async {
    // Catat nilai sekarang, karena keranjang dikosongkan setelah selesai
    final totalBelanja = _totalBelanjaCart;
    final totalItem = _totalItemCart;
    final namaPelanggan = _pelangganTerpilih?.namaPelanggan ?? 'Pelanggan Umum';

    try {
      final nomorFaktur = await DatabaseHelper.instance.generateNomorFaktur();

      // Nota induk (nama kasir dan pelanggan ikut dicatat untuk struk thermal)
      final trx = Transaksi(
        nomorFaktur: nomorFaktur,
        tanggalTransaksi: DateTime.now().toIso8601String(),
        idKaryawan: _activeCashierId,
        idPelanggan: _pelangganTerpilih?.id,
        totalItem: totalItem,
        totalBelanja: totalBelanja,
        nominalBayar: nominalBayar,
        nominalKembali: kembali,
        metodePembayaran: metode,
        statusTransaksi: 'SELESAI',
        namaKaryawan: _activeCashierName,
        namaPelanggan: namaPelanggan,
      );

      // Rincian barang (idTransaksi diisi otomatis saat disimpan)
      final details = _cart.values.map((item) {
        return DetailTransaksi(
          idTransaksi: 0,
          idProduk: item.produk.id!,
          namaProduk: item.produk.nama,
          hargaSatuan: item.produk.hargaJual,
          jumlahQty: item.kuantiti,
          subtotal: item.subtotal,
        );
      }).toList();

      // Simpan + potong stok dalam satu transaksi ACID
      await DatabaseHelper.instance.simpanTransaksi(trx, details);

      if (!mounted) return;
      _tampilkanStruk(trx: trx, details: details);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan transaksi: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Struk digital setelah transaksi berhasil (dengan tombol Struk Thermal 58mm)
  void _tampilkanStruk({
    required Transaksi trx,
    required List<DetailTransaksi> details,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 28),
            SizedBox(width: 8),
            Text('Transaksi Berhasil!'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No Faktur: ${trx.nomorFaktur}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'Waktu: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
            ),
            Text('Kasir: ${trx.namaKaryawan ?? "-"}'),
            Text('Pelanggan: ${trx.namaPelanggan ?? "Pelanggan Umum"}'),
            Text('Metode: ${trx.metodePembayaran}'),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Belanja:'),
                Text(
                  _currency.format(trx.totalBelanja),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Uang Bayar:'),
                Text(_currency.format(trx.nominalBayar)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Uang Kembali:'),
                Text(
                  _currency.format(trx.nominalKembali),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Preview, salin, kirim WA, dan cetak struk thermal 58mm (M15)
          OutlinedButton.icon(
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Struk Thermal 58mm'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1E3A8A),
              side: const BorderSide(color: Color(0xFF1E3A8A)),
            ),
            onPressed: () {
              ThermalReceiptHelper.showThermalPreviewDialog(
                ctx,
                transaksi: trx,
                details: details,
              );
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A8A),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _resetCart();
              _muatKatalogProduk(); // Segarkan stok setelah dipotong
            },
            child: const Text(
              'Transaksi Baru',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}