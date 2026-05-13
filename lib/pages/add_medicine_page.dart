import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddMedicinePage extends StatefulWidget {
  const AddMedicinePage({super.key});

  @override
  State<AddMedicinePage> createState() => _AddMedicinePageState();
}

class _AddMedicinePageState extends State<AddMedicinePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();

  int? _mfdMonth;
  int? _mfdYear;
  int? _expiryMonth;
  int? _expiryYear;
  String _selectedNature = 'Allopathy';
  String _selectedType = 'Tablet';
  int _quantity = 1;
  bool _isLoading = false;

  final List<String> _natureOptions = ['Allopathy', 'Homeopathy', 'Ayurvedic'];
  final List<String> _typeOptions = ['Tablet', 'Capsule', 'Syrup', 'Powder', 'Inhaler', 'Drops', 'Ointment', 'Injection', 'Tube', 'Spray'];

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _isExpiryRequired => _selectedNature == 'Allopathy';

  String _formatMonthYear(int month, int year) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[month - 1]} $year';
  }

  String? get _mfdDisplay => _mfdMonth != null && _mfdYear != null
      ? _formatMonthYear(_mfdMonth!, _mfdYear!)
      : null;

  String? get _expiryDisplay => _expiryMonth != null && _expiryYear != null
      ? _formatMonthYear(_expiryMonth!, _expiryYear!)
      : null;

  Future<void> _selectMonthYear(BuildContext context, bool isExpiry) async {
    final now = DateTime.now();
    int selectedMonth = isExpiry ? (_expiryMonth ?? now.month) : (_mfdMonth ?? now.month);
    int selectedYear = isExpiry ? (_expiryYear ?? now.year) : (_mfdYear ?? now.year);

    final result = await showDialog<DateTime>(
      context: context,
      builder: (context) => _MonthYearPickerDialog(
        initialMonth: selectedMonth,
        initialYear: selectedYear,
        isExpiry: isExpiry,
      ),
    );

    if (result != null) {
      setState(() {
        if (isExpiry) {
          _expiryMonth = result.month;
          _expiryYear = result.year;
        } else {
          _mfdMonth = result.month;
          _mfdYear = result.year;
        }
      });
    }
  }

  bool get _isValidDateRange {
    if (_mfdMonth == null || _mfdYear == null) return true;
    if (_expiryMonth == null || _expiryYear == null) return true;

    final mfd = DateTime(_mfdYear!, _mfdMonth!);
    final expiry = DateTime(_expiryYear!, _expiryMonth!);

    return !expiry.isBefore(mfd);
  }

  Future<void> _saveMedicine() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isExpiryRequired && (_expiryMonth == null || _expiryYear == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expiry date is required for Allopathy medicines'),
          backgroundColor: Color(0xFFba1a1a),
        ),
      );
      return;
    }

    if (!_isValidDateRange) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expiry date cannot be before manufacturing date'),
          backgroundColor: Color(0xFFba1a1a),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final firestore = FirebaseFirestore.instance;
      final now = DateTime.now();

      // Create DateTime for MFD (first day of month)
      Timestamp? mfdTimestamp;
      if (_mfdMonth != null && _mfdYear != null) {
        mfdTimestamp = Timestamp.fromDate(DateTime(_mfdYear!, _mfdMonth!, 1));
      }

      // Create DateTime for Expiry (first day of month)
      Timestamp? expiryTimestamp;
      if (_expiryMonth != null && _expiryYear != null) {
        expiryTimestamp = Timestamp.fromDate(DateTime(_expiryYear!, _expiryMonth!, 1));
      }

      await firestore.collection('medicines').add({
        'name': _nameController.text.trim(),
        'nameLowercase': _nameController.text.trim().toLowerCase(),
        'nature': _selectedNature,
        'medicineType': _selectedType,
        'manufacturingDate': mfdTimestamp,
        'expiryDate': expiryTimestamp,
        'quantity': _quantity,
        'storageLocation': _locationController.text.trim(),
        'description': _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        'registrationTime': Timestamp.now(),
        'createdAt': now.toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Medicine saved successfully!'),
            backgroundColor: Color(0xFF006e2d),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e, stackTrace) {
      debugPrint('Firebase Error: $e');
      debugPrint('Stack Trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving medicine: $e'),
            backgroundColor: const Color(0xFFba1a1a),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFf7f9fb),
      body: SafeArea(
        child: Stack(
          children: [
            Form(
              key: _formKey,
              child: CustomScrollView(
                slivers: [
                  // Top App Bar
                  SliverAppBar(
                    floating: true,
                    pinned: false,
                    expandedHeight: 72,
                    backgroundColor: Colors.white.withOpacity(0.9),
                    shadowColor: Colors.black.withOpacity(0.05),
                    surfaceTintColor: Colors.transparent,
                    automaticallyImplyLeading: false,
                    flexibleSpace: FlexibleSpaceBar(
                      background: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        alignment: Alignment.bottomCenter,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: () => Navigator.pop(context),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFeceef0),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_back,
                                      color: Color(0xFF004ac6),
                                      size: 24,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'Add New Medicine',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF191c1e),
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563eb).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF004ac6).withOpacity(0.1),
                                ),
                              ),
                              child: const Icon(
                                Icons.medical_services_outlined,
                                color: Color(0xFF004ac6),
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Content
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Header
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Inventory Registration',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF191c1e),
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Enter clinical specifications to update the central supply repository.',
                              style: TextStyle(
                                fontSize: 15,
                                color: Color(0xFF434655),
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 40),

                        // Name Field
                        _buildInputField(
                          label: 'MEDICINE NAME',
                          hintText: 'e.g. Amoxicillin 500mg',
                          controller: _nameController,
                          suffixIcon: Icons.edit_outlined,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter medicine name';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 32),

                        // Nature Dropdown
                        _buildDropdownField(
                          label: 'NATURE',
                          value: _selectedNature,
                          items: _natureOptions,
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedNature = value);
                            }
                          },
                        ),

                        const SizedBox(height: 32),

                        // Date Fields
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth > 500;
                            if (isWide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildMfdField()),
                                  const SizedBox(width: 16),
                                  Expanded(child: _buildExpiryField()),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                _buildMfdField(),
                                const SizedBox(height: 16),
                                _buildExpiryField(),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 32),

                        // Type and Quantity
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isWide = constraints.maxWidth > 500;
                            if (isWide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 7, child: _buildTypeDropdown()),
                                  const SizedBox(width: 16),
                                  Expanded(flex: 5, child: _buildQuantityStepper()),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                _buildTypeDropdown(),
                                const SizedBox(height: 16),
                                _buildQuantityStepper(),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 32),

                        // Storage Location
                        _buildInputField(
                          label: 'STORAGE LOCATION',
                          hintText: 'e.g. Cabinet A, Shelf 3',
                          controller: _locationController,
                          prefixIcon: Icons.location_on_outlined,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter storage location';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 32),

                        // Description / Usage
                        _buildDescriptionField(),
                      ]),
                    ),
                  ),
                ],
              ),
            ),

            // Fixed Bottom Save Button
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 20,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: GestureDetector(
                  onTap: _isLoading ? null : _saveMedicine,
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: _isLoading
                          ? null
                          : const LinearGradient(
                              colors: [Color(0xFF004ac6), Color(0xFF2563eb)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                      color: _isLoading ? const Color(0xFF737686) : null,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: _isLoading
                          ? null
                          : [
                              BoxShadow(
                                color: const Color(0xFF004ac6).withOpacity(0.2),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isLoading) ...[
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ] else ...[
                          const Icon(Icons.save, color: Colors.white, size: 24),
                          const SizedBox(width: 12),
                        ],
                        Text(
                          _isLoading ? 'Saving...' : 'Save Medicine',
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required String hintText,
    required TextEditingController controller,
    IconData? suffixIcon,
    IconData? prefixIcon,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF737686),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFeceef0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextFormField(
            controller: controller,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Color(0xFF191c1e),
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: const TextStyle(
                color: Color(0xFFc3c6d7),
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: prefixIcon != null
                  ? Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Icon(prefixIcon, color: const Color(0xFF737686), size: 24),
                    )
                  : null,
              prefixIconConstraints: prefixIcon != null
                  ? const BoxConstraints(minWidth: 48, minHeight: 48)
                  : const BoxConstraints(),
              suffixIcon: suffixIcon != null
                  ? Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Icon(suffixIcon, color: const Color(0xFFc3c6d7), size: 20),
                    )
                  : null,
              suffixIconConstraints: suffixIcon != null
                  ? const BoxConstraints(minWidth: 48, minHeight: 48)
                  : const BoxConstraints(),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
            ),
            validator: validator,
          ),
        ),
      ],
    );
  }

  Widget _buildDescriptionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DESCRIPTION / USAGE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF737686),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFeceef0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextFormField(
            controller: _descriptionController,
            maxLines: 4,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Color(0xFF191c1e),
            ),
            decoration: const InputDecoration(
              hintText: 'e.g. Take one tablet three times daily after meals',
              hintStyle: TextStyle(
                color: Color(0xFFc3c6d7),
                fontWeight: FontWeight.w500,
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMfdField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'MANUFACTURING DATE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF737686),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _selectMonthYear(context, false),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: const Color(0xFFeceef0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _mfdDisplay ?? 'Select month & year',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: _mfdDisplay != null
                        ? const Color(0xFF191c1e)
                        : const Color(0xFFc3c6d7),
                  ),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  color: Color(0xFFc3c6d7),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpiryField() {
    final isRequired = _isExpiryRequired;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'EXPIRY DATE${isRequired ? ' (CRITICAL)' : ''}',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isRequired ? const Color(0xFFae0010) : const Color(0xFF737686),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => _selectMonthYear(context, true),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: isRequired
                  ? const Color(0xFFd52022).withOpacity(0.05)
                  : const Color(0xFFeceef0),
              borderRadius: BorderRadius.circular(12),
              border: isRequired
                  ? Border.all(
                      color: const Color(0xFFae0010).withOpacity(0.1),
                    )
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _expiryDisplay ?? 'Select month & year',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isRequired ? FontWeight.w700 : FontWeight.w500,
                    color: _expiryDisplay != null
                        ? const Color(0xFFae0010)
                        : const Color(0xFFc3c6d7),
                  ),
                ),
                Icon(
                  Icons.event_busy_outlined,
                  color: const Color(0xFFae0010).withOpacity(0.5),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF737686),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: const Color(0xFFeceef0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              icon: const Icon(Icons.expand_more, color: Color(0xFF737686)),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Color(0xFF191c1e),
              ),
              items: items.map((item) {
                return DropdownMenuItem<String>(value: item, child: Text(item));
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeDropdown() {
    return _buildDropdownField(
      label: 'MEDICINE TYPE',
      value: _selectedType,
      items: _typeOptions,
      onChanged: (value) {
        if (value != null) setState(() => _selectedType = value);
      },
    );
  }

  Widget _buildQuantityStepper() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'QUANTITY',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF737686),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFeceef0),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_quantity > 1) setState(() => _quantity--);
                  },
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.remove, color: Color(0xFF004ac6), size: 20),
                  ),
                ),
              ),
              SizedBox(
                width: 60,
                child: TextField(
                  controller: TextEditingController(text: _quantity.toString()),
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF191c1e),
                  ),
                  decoration: const InputDecoration(border: InputBorder.none),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (value) {
                    if (value.isNotEmpty && int.tryParse(value) != null) {
                      setState(() => _quantity = int.parse(value));
                    }
                  },
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _quantity++),
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.add, color: Color(0xFF004ac6), size: 20),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthYearPickerDialog extends StatefulWidget {
  final int initialMonth;
  final int initialYear;
  final bool isExpiry;

  const _MonthYearPickerDialog({
    required this.initialMonth,
    required this.initialYear,
    required this.isExpiry,
  });

  @override
  State<_MonthYearPickerDialog> createState() => _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<_MonthYearPickerDialog> {
  late int _selectedMonth;
  late int _selectedYear;
  late int _minYear;
  late int _maxYear;

  final List<String> _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  @override
  void initState() {
    super.initState();
    _selectedMonth = widget.initialMonth;
    _selectedYear = widget.initialYear;

    final now = DateTime.now();
    if (widget.isExpiry) {
      _minYear = now.year - 10;
      _maxYear = now.year + 20;
    } else {
      _minYear = now.year - 50;
      _maxYear = now.year; // Cannot be in the future for MFD
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.isExpiry ? 'Select Expiry Date' : 'Select Manufacturing Date',
        style: const TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Year selector with arrows
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _selectedYear > _minYear
                      ? () => setState(() => _selectedYear--)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                  color: const Color(0xFF004ac6),
                ),
                Container(
                  width: 100,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFeceef0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      _selectedYear.toString(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF191c1e),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _selectedYear < _maxYear
                      ? () => setState(() => _selectedYear++)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                  color: const Color(0xFF004ac6),
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Month grid
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(12, (index) {
                final month = index + 1;
                final isDisabled = !widget.isExpiry &&
                    _selectedYear == DateTime.now().year &&
                    month > DateTime.now().month;
                final isSelected = month == _selectedMonth;

                return GestureDetector(
                  onTap: isDisabled
                      ? null
                      : () {
                          setState(() => _selectedMonth = month);
                        },
                  child: Container(
                    width: 60,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF004ac6)
                          : isDisabled
                              ? const Color(0xFFeceef0).withOpacity(0.5)
                              : const Color(0xFFeceef0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        _months[index].substring(0, 3),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : isDisabled
                                  ? const Color(0xFF737686).withOpacity(0.5)
                                  : const Color(0xFF191c1e),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, DateTime(_selectedYear, _selectedMonth)),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
