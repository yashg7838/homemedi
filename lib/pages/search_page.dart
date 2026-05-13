import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'medicine_details_page.dart';

class MedicineSearchResult {
  final String id;
  final String name;
  final String icon;
  final String location;
  final String quantity;
  final bool isLowStock;
  final String type;
  final String? description;
  final String? dosage;
  final String? instructions;
  final String? temperature;
  final String? temperatureHint;
  final Timestamp? mfdDate;
  final Timestamp? expiryDate;
  final Timestamp? registrationTime;

  MedicineSearchResult({
    required this.id,
    required this.name,
    required this.icon,
    required this.location,
    required this.quantity,
    this.isLowStock = false,
    required this.type,
    this.description,
    this.dosage,
    this.instructions,
    this.temperature,
    this.temperatureHint,
    this.mfdDate,
    this.expiryDate,
    this.registrationTime,
  });

  factory MedicineSearchResult.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MedicineSearchResult(
      id: doc.id,
      name: data['name'] ?? '',
      icon: data['medicineType']?.toString().toLowerCase() ?? 'medication',
      location: data['storageLocation'] ?? '',
      quantity: data['quantity']?.toString() ?? '',
      isLowStock: (data['quantity'] ?? 0) < 5,
      type: data['medicineType'] ?? '',
      description: data['description'],
      dosage: data['dosage'],
      instructions: data['instructions'],
      temperature: data['temperature'],
      temperatureHint: data['temperatureHint'],
      mfdDate: data['manufacturingDate'],
      expiryDate: data['expiryDate'],
      registrationTime: data['registrationTime'],
    );
  }

  String get mfdDisplay {
    if (mfdDate == null) return 'N/A';
    final date = mfdDate!.toDate();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.year}';
  }

  String get expiryDisplay {
    if (expiryDate == null) return 'N/A';
    final date = expiryDate!.toDate();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.year}';
  }

  bool get isNearingExpiry {
    if (expiryDate == null) return false;
    final expiry = expiryDate!.toDate();
    final now = DateTime.now();
    final sixMonthsFromNow = DateTime(now.year, now.month + 6, now.day);
    return expiry.isBefore(sixMonthsFromNow);
  }
}

IconData _getIconData(String icon) {
  switch (icon) {
    case 'tablet':
      return Icons.medication_outlined;
    case 'capsule':
      return Icons.medication_outlined;
    case 'syrup':
      return Icons.vaccines_outlined;
    case 'powder':
      return Icons.medication_outlined;
    case 'inhaler':
      return Icons.air_outlined;
    default:
      return Icons.medication_outlined;
  }
}

const _filterOptions = ['All', 'Antibiotics', 'Pain Relief', 'Emergency'];

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _query = '';
  String _selectedFilter = 'All';
  List<MedicineSearchResult> _medicines = [];
  bool _isLoading = false;
  bool _hasMore = true;
  DocumentSnapshot? _lastDocument;

  Timer? _debounceTimer;
  static const int _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && _hasMore) {
        _fetchMedicines(append: true);
      }
    }
  }

  void _onSearchChanged(String value) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      setState(() {
        _query = value;
        _medicines = [];
        _lastDocument = null;
        _hasMore = true;
      });
      if (value.isNotEmpty) {
        _fetchMedicines();
      }
    });
  }

  Future<void> _fetchMedicines({bool append = false}) async {
    if (_isLoading) return;
    if (!_hasMore && append) return;

    setState(() => _isLoading = true);

    try {
      Query query = FirebaseFirestore.instance
          .collection('medicines')
          .orderBy('nameLowercase')
          .startAfter(_lastDocument != null ? [_lastDocument!['nameLowercase']] : [])
          .limit(_pageSize);

      if (_query.isNotEmpty) {
        final queryLower = _query.toLowerCase();
        final queryLowerEnd = queryLower.substring(0, queryLower.length - 1) +
            String.fromCharCode(queryLower.codeUnitAt(queryLower.length - 1) + 1);

        final queryUpper = _query.toUpperCase();
        final queryUpperEnd = queryUpper.substring(0, queryUpper.length - 1) +
            String.fromCharCode(queryUpper.codeUnitAt(queryUpper.length - 1) + 1);

        final queryCap = _query.isNotEmpty ? _query[0].toUpperCase() + (_query.length > 1 ? _query.substring(1).toLowerCase() : '') : '';
        final queryCapEnd = queryCap.isNotEmpty ? queryCap.substring(0, queryCap.length - 1) +
            String.fromCharCode(queryCap.codeUnitAt(queryCap.length - 1) + 1) : '';

        // Query name field with original query
        final queryByName = FirebaseFirestore.instance
            .collection('medicines')
            .where('name', isGreaterThanOrEqualTo: _query)
            .where('name', isLessThan: _query.substring(0, _query.length - 1) +
                String.fromCharCode(_query.codeUnitAt(_query.length - 1) + 1))
            .orderBy('name')
            .limit(_pageSize);

        // Query nameLowercase field with lowercase query (for newer data)
        final queryByNameLowerField = FirebaseFirestore.instance
            .collection('medicines')
            .where('nameLowercase', isGreaterThanOrEqualTo: queryLower)
            .where('nameLowercase', isLessThan: queryLowerEnd)
            .orderBy('nameLowercase')
            .limit(_pageSize);

        // Query name field with uppercase query (for older all-caps data)
        final queryByNameUpper = FirebaseFirestore.instance
            .collection('medicines')
            .where('name', isGreaterThanOrEqualTo: queryUpper)
            .where('name', isLessThan: queryUpperEnd)
            .orderBy('name')
            .limit(_pageSize);

        // Query name field with capitalized query (for older capitalized data)
        final queryByNameCap = FirebaseFirestore.instance
            .collection('medicines')
            .where('name', isGreaterThanOrEqualTo: queryCap)
            .where('name', isLessThan: queryCapEnd)
            .orderBy('name')
            .limit(_pageSize);

        // Execute all queries and combine results
        final results = await Future.wait([
          queryByName.get(), 
          queryByNameLowerField.get(),
          queryByNameUpper.get(),
          queryByNameCap.get(),
        ]);

        final allDocs = [
          ...results[0].docs, 
          ...results[1].docs,
          ...results[2].docs,
          ...results[3].docs,
        ];

        // Deduplicate by document ID
        final uniqueDocs = <String, QueryDocumentSnapshot>{};
        for (final doc in allDocs) {
          uniqueDocs[doc.id] = doc;
        }

        final deduplicatedDocs = uniqueDocs.values.toList();

        // Optional: sort results locally to present them in a consistent alphabetical order
        deduplicatedDocs.sort((a, b) {
          final String nameA = (a.data() as Map<String, dynamic>)['name']?.toString().toLowerCase() ?? '';
          final String nameB = (b.data() as Map<String, dynamic>)['name']?.toString().toLowerCase() ?? '';
          return nameA.compareTo(nameB);
        });

        final newMedicines = deduplicatedDocs
            .map((doc) => MedicineSearchResult.fromFirestore(doc))
            .toList();

        setState(() {
          if (append) {
            _medicines.addAll(newMedicines);
          } else {
            _medicines = newMedicines;
          }
          _hasMore = newMedicines.length == _pageSize;
          if (deduplicatedDocs.isNotEmpty) {
            _lastDocument = deduplicatedDocs.last;
          }
          _isLoading = false;
        });
      } else {
        // No query - load all medicines ordered by name
        final snapshot = await query.get();

        final newMedicines = snapshot.docs
            .map((doc) => MedicineSearchResult.fromFirestore(doc))
            .toList();

        setState(() {
          if (append) {
            _medicines.addAll(newMedicines);
          } else {
            _medicines = newMedicines;
          }
          _hasMore = newMedicines.length == _pageSize;
          if (snapshot.docs.isNotEmpty) {
            _lastDocument = snapshot.docs.last;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching medicines: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFf7f9fb),
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              color: Colors.white.withOpacity(0.9),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_back,
                        color: Color(0xFF004ac6),
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Clinical Inventory',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF004ac6),
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),

            // Search and Content
            Expanded(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Search Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFeceef0),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF004ac6).withOpacity(0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF191c1e),
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Search medicine...',
                            hintStyle: TextStyle(
                              color: Color(0xFF737686),
                              fontWeight: FontWeight.w500,
                            ),
                            prefixIcon: Padding(
                              padding: EdgeInsets.only(left: 16, right: 8),
                              child: Icon(
                                Icons.search,
                                color: Color(0xFF004ac6),
                                size: 28,
                              ),
                            ),
                            prefixIconConstraints: BoxConstraints(
                              minWidth: 56,
                              minHeight: 48,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Filter Chips
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _filterOptions.map((filter) {
                            final isSelected = _selectedFilter == filter;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _selectedFilter = filter);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF004ac6)
                                        : const Color(0xFFeceef0),
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    filter,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? Colors.white
                                          : const Color(0xFF434655),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 24),
                  ),

                  // Results Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _query.isEmpty
                            ? 'Recent Medicines'
                            : 'Search Results (${_medicines.length})${_hasMore ? '+' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF737686),
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 16),
                  ),

                  // Results List
                  if (_medicines.isEmpty && !_isLoading && _query.isEmpty)
                    SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(48),
                          child: Column(
                            children: [
                              Icon(
                                Icons.search,
                                size: 64,
                                color: const Color(0xFF737686).withOpacity(0.5),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Start typing to search medicines',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF434655),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else if (_medicines.isEmpty && !_isLoading)
                    SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(48),
                          child: Column(
                            children: [
                              Icon(
                                Icons.search_off,
                                size: 64,
                                color: const Color(0xFF737686).withOpacity(0.5),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No medicines found',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF434655),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          if (index == _medicines.length) {
                            // Loading indicator at bottom
                            return _hasMore
                                ? const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF004ac6),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink();
                          }
                          final medicine = _medicines[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 6,
                            ),
                            child: _MedicineResultCard(
                              medicine: medicine,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => MedicineDetailsPage(
                                      name: medicine.name,
                                      type: medicine.type,
                                      description: medicine.description ?? '',
                                      dosage: medicine.dosage ?? '',
                                      quantity: medicine.quantity,
                                      instructions: medicine.instructions ?? '',
                                      location: medicine.location,
                                      temperature: medicine.temperature ?? '',
                                      temperatureHint: medicine.temperatureHint ?? '',
                                      batchId: 'N/A',
                                      mfdDate: medicine.mfdDisplay,
                                      expiryDate: medicine.expiryDisplay,
                                      isLowStock: medicine.isLowStock,
                                      isNearingExpiry: medicine.isNearingExpiry,
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                        childCount: _medicines.length + (_hasMore ? 1 : 0),
                      ),
                    ),

                  // Bottom padding
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 32),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicineResultCard extends StatelessWidget {
  final MedicineSearchResult medicine;
  final VoidCallback onTap;

  const _MedicineResultCard({
    required this.medicine,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF191c1e).withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF004ac6).withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _getIconData(medicine.icon),
                color: const Color(0xFF004ac6),
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medicine.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF191c1e),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: Color(0xFF737686),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          medicine.location,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF434655),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: medicine.isLowStock
                        ? const Color(0xFFba1a1a).withOpacity(0.1)
                        : const Color(0xFF7cf994).withOpacity(0.3),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: medicine.isLowStock
                              ? const Color(0xFFba1a1a)
                              : const Color(0xFF006e2d),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'In Stock',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: medicine.isLowStock
                              ? const Color(0xFFba1a1a)
                              : const Color(0xFF006e2d),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  medicine.isLowStock
                      ? 'Low: ${medicine.quantity}'
                      : 'Qty: ${medicine.quantity}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        medicine.isLowStock ? FontWeight.w700 : FontWeight.w500,
                    color: medicine.isLowStock
                        ? const Color(0xFFba1a1a)
                        : const Color(0xFF737686),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
