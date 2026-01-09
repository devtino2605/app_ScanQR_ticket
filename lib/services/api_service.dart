import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '/models/trip_model.dart';
import '/models/passenger_model.dart';
import '/models/freight_model.dart';

class ApiService {
  static String baseUrl = 'http://192.168.1.1:8080/api'; // URL mặc định
  
  // Cập nhật baseUrl
  static void updateBaseUrl(String newBaseUrl) {
    baseUrl = newBaseUrl;
  }
  
  //test ip kết nối server
  Future<void> testConnection() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(Duration(seconds: 5));
      
      // Nếu server phản hồi (bất kể status code) thì coi như kết nối thành công
      print('Server responded with status: ${response.statusCode}');
    } catch (e) {
      // Ném lại exception để caller xử lý
      rethrow;
    }
  }

  // Đăng nhập và lưu token
  Future<String> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // API trả về token trong result.accessToken
        final token = data['result']?['accessToken'];
        if (token != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('accessToken', token); // Lưu token
          return token;
        } else {
          throw Exception('Token không hợp lệ - không tìm thấy accessToken trong response');
        }
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Đăng nhập thất bại');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Lấy danh sách chuyến đi của tài xế
  Future<List<Trip>> getDriverTrips() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      final response = await http.get(
        Uri.parse('$baseUrl/trips/driver/my-trips'),
        headers: {'Authorization': 'Bearer $token'},
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('Response data: $data'); 
        
        // Kiểm tra nếu data là Map và có key 'result' hoặc tương tự
        if (data is Map<String, dynamic>) {
          // Nếu API trả về format như {result: [...]} hoặc {data: [...]}
          List<dynamic> trips;
          if (data.containsKey('result')) {
            trips = data['result'] as List<dynamic>;
          } else if (data.containsKey('data')) {
            trips = data['data'] as List<dynamic>;
          } else if (data.containsKey('trips')) {
            trips = data['trips'] as List<dynamic>;
          } else {
            throw Exception('Không tìm thấy anh sách chuyến đi trong response: ${data.keys}');
          }
          
          // DEBUG: In ra route_stops và city/address của trip đầu tiên
          if (trips.isNotEmpty) {
            print('DEBUG First trip: ${trips[0]}');
            print('DEBUG start_city: ${trips[0]['start_city']}');
            print('DEBUG start_address: ${trips[0]['start_address']}');
            print('DEBUG end_city: ${trips[0]['end_city']}');
            print('DEBUG end_address: ${trips[0]['end_address']}');
            if (trips[0]['route_stops'] != null) {
              print('DEBUG route_stops found: ${trips[0]['route_stops']}');
            } else {
              print('DEBUG route_stops is NULL');
            }
          }
          
          return trips.map((json) => Trip.fromJson(json)).toList();
        } else if (data is List<dynamic>) {
          return data.map((json) => Trip.fromJson(json)).toList();
        } else {
          throw Exception('Format response không đúng: ${data.runtimeType}');
        }
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể lấy danh sách chuyến đi');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  Future<Map<String, dynamic>> validateBookingTrip(int tripId, String bookingCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/tickets/validate-booking-trip');
      print('Request body: {tripId: $tripId, bookingCode: $bookingCode}');

      final response = await http.post(
        Uri.parse('$baseUrl/tickets/validate-booking-trip'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'tripId': tripId, 'bookingCode': bookingCode}),
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Vé này không thuộc về chuyến đi hiện tại hoặc chuyến đi không tồn tại');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Cập nhật trạng thái vé
  Future<Map<String, dynamic>> updateTicketStatus(List<String> ticketCodes, String status, String reason) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/tickets/update-status');
      print('Request body: {ticketCodes: $ticketCodes, status: $status, reason: $reason}');

      final response = await http.patch(
        Uri.parse('$baseUrl/tickets/update-status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'ticketCodes': ticketCodes,
          'status': status,
          'reason': reason,
        }),
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể cập nhật trạng thái vé');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Cập nhật trạng thái chuyến đi
  Future<Map<String, dynamic>> updateTripStatus(int tripId, String status) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/trips/$tripId/status');
      print('Request body: {status: $status}');

      final response = await http.put(
        Uri.parse('$baseUrl/trips/$tripId/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'status': status,
        }),
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể cập nhật trạng thái chuyến đi');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Lấy danh sách khách hàng của chuyến đi
  Future<List<Passenger>> getTripPassengers(int tripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/tickets/trip/$tripId/passengers');

      final response = await http.get(
        Uri.parse('$baseUrl/tickets/trip/$tripId/passengers'),
        headers: {'Authorization': 'Bearer $token'},
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Kiểm tra nếu data là Map và có key 'result'
        if (data is Map<String, dynamic>) {
          if (data.containsKey('result') && data['result'] is Map<String, dynamic>) {
            final result = data['result'] as Map<String, dynamic>;
            if (result.containsKey('passengers') && result['passengers'] is List) {
              final passengers = result['passengers'] as List<dynamic>;
              return passengers.map((json) => Passenger.fromJson(json)).toList();
            } else {
              throw Exception('Không tìm thấy danh sách passengers trong result: ${result.keys}');
            }
          } else if (data.containsKey('data')) {
            final passengers = data['data'] as List<dynamic>;
            return passengers.map((json) => Passenger.fromJson(json)).toList();
          } else if (data.containsKey('passengers')) {
            final passengers = data['passengers'] as List<dynamic>;
            return passengers.map((json) => Passenger.fromJson(json)).toList();
          } else {
            throw Exception('Không tìm thấy danh sách khách hàng trong response: ${data.keys}');
          }
        } else if (data is List<dynamic>) {
          return data.map((json) => Passenger.fromJson(json)).toList();
        } else {
          throw Exception('Format response không đúng: ${data.runtimeType}');
        }
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể lấy danh sách khách hàng');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Đăng xuất
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('accessToken');
  }

  // Kiểm tra trạng thái đăng nhập
  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accessToken') != null;
  }

  // ==================== FREIGHT API ====================
  
  // Lấy danh sách hàng ký gửi của chuyến đi
  Future<List<Freight>> getTripFreights(int tripId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/cargo/trip/$tripId');

      final response = await http.get(
        Uri.parse('$baseUrl/cargo/trip/$tripId'),
        headers: {'Authorization': 'Bearer $token'},
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        if (data is Map<String, dynamic>) {
          // Backend trả về: {"code": 200, "message": "...", "result": {"content": [...]}}
          if (data.containsKey('result') && data['result'] is Map) {
            final result = data['result'] as Map<String, dynamic>;
            if (result.containsKey('content') && result['content'] is List) {
              final freights = result['content'] as List<dynamic>;
              return freights.map((json) => Freight.fromJson(json)).toList();
            }
            throw Exception('Không tìm thấy content trong result');
          } else if (data.containsKey('result') && data['result'] is List) {
            final freights = data['result'] as List<dynamic>;
            return freights.map((json) => Freight.fromJson(json)).toList();
          } else if (data.containsKey('content') && data['content'] is List) {
            final freights = data['content'] as List<dynamic>;
            return freights.map((json) => Freight.fromJson(json)).toList();
          }
          throw Exception('Không tìm thấy danh sách hàng ký gửi trong response: ${data.keys}');
        } else if (data is List<dynamic>) {
          return data.map((json) => Freight.fromJson(json)).toList();
        }
        throw Exception('Format response không đúng: ${data.runtimeType}');
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể lấy danh sách hàng ký gửi');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Xác thực mã ký gửi hàng với chuyến đi
  Future<Map<String, dynamic>> validateFreightTrip(int tripId, String freightCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/cargo/validate');
      print('Request body: {tripId: $tripId, cargoCode: $freightCode}');

      final response = await http.post(
        Uri.parse('$baseUrl/cargo/validate-cargo-trip'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'tripId': tripId, 'cargoCode': freightCode}),
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Hàng ký gửi không thuộc về chuyến đi này');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Xác thực QR người nhận hàng
  Future<Map<String, dynamic>> verifyReceiverQr(String qrToken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/cargo/verify-qr-pickup');
      print('Request body: {qrToken: $qrToken}');

      final response = await http.post(
        Uri.parse('$baseUrl/cargo/verify-qr-pickup'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'qrToken': qrToken}),
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể xác thực QR người nhận');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }

  // Cập nhật trạng thái hàng ký gửi
  Future<Map<String, dynamic>> updateFreightStatus(String cargoCode, String status, {String? notes, String? location}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('accessToken');
      if (token == null) throw Exception('Chưa đăng nhập');

      print('Calling API: $baseUrl/cargo/$cargoCode/status');
      print('Request body: {status: $status, notes: $notes, location: $location}');

      final requestBody = <String, dynamic>{
        'status': status,
      };
      
      if (notes != null && notes.isNotEmpty) {
        requestBody['notes'] = notes;
      }
      
      if (location != null && location.isNotEmpty) {
        requestBody['location'] = location;
      }

      final response = await http.put(
        Uri.parse('$baseUrl/cargo/$cargoCode/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(requestBody),
      );
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        await prefs.remove('accessToken');
        throw Exception('Phiên đăng nhập đã hết hạn');
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Không thể cập nhật trạng thái hàng ký gửi');
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi kết nối: $e');
    }
  }
}