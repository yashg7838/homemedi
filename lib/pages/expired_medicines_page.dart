import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'search_page.dart';
import 'medicine_details_page.dart';

class ExpiredMedicinesPage extends StatefulWidget {
  const ExpiredMedicinesPage({super.key});

  @override
  State<ExpiredMedicinesPage> createState() => _ExpiredMedicinesPageState();
}

class _ExpiredMedicinesPageState extends State<ExpiredMedicinesPage> {
  final ScrollController _scrollController = ScrollController();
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
    _fetchExpiredMedicines();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && _hasMore) {
        _fetchExpiredMedicines(append: true);
      }
    }
  }

  Future<void> _fetchExpiredMedicines({bool append = false}) async {
    if (_isLoading) return;
    if (!_hasMore && append) return;

    setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final threeMonthsFromNow = DateTime(now.year, now.month + 3, now.day);

      Query query = FirebaseFirestore.instance
          .collection('medicines')
          .where('expiryDate', isLessThan: Timestamp.fromDate(threeMonthsFromNow))
          .where('expiryDate', isGreaterThan: Timestamp.fromDate(now))
          .orderBy('expiryDate')
          .limit(_pageSize);

      if (_lastDocument != null && append) {
        query = query.startAfter([_lastDocument!['expiryDate']]);
      }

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
    } catch (e) {
      debugPrint('Error fetching expired medicines: $e');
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
                  const Expanded(
                    child: Text(
                      'Expiring Soon',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF004ac6),
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFae0010).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFae0010),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_medicines.length}${_hasMore ? '+' : ''} items',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFae0010),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Warning Banner
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFae0010).withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFae0010).withOpacity(0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFFae0010).withOpacity(0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.access_time,
                                color: Color(0xFFae0010),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Expiring within 3 months',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFae0010),
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'These medicines should be used or disposed of soon.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF434655),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 16),
                  ),

                  // Results List
                  if (_medicines.isEmpty && !_isLoading)
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(48),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF006e2d).withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_circle_outline,
                                  size: 48,
                                  color: Color(0xFF006e2d),
                                ),
                              ),
                              const SizedBox(height: 24),
                              const Text(
                                'All medicines are fresh',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF191c1e),
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'No medicines expiring within the next 3 months.',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF434655),
                                ),
                                textAlign: TextAlign.center,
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
                            child: _ExpiredMedicineCard(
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

class _ExpiredMedicineCard extends StatelessWidget {
  final MedicineSearchResult medicine;
  final VoidCallback onTap;

  const _ExpiredMedicineCard({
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
          border: Border.all(
            color: const Color(0xFFae0010).withOpacity(0.2),
          ),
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
                color: const Color(0xFFae0010).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFae0010),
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
                    color: const Color(0xFFae0010).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 12,
                        color: Color(0xFFae0010),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Expiring',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFae0010),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  medicine.expiryDisplay,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFae0010),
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
