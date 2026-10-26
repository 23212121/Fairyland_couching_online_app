package com.fairyland.academic.service;

import org.springframework.beans.factory.annotation.Autowired;

import com.fairyland.academic.domain.AdmissionSms;
import com.fairyland.academic.domain.Course;
import com.fairyland.academic.domain.StudentEnrollment;
import com.fairyland.academic.domain.StudentFeeAccount;
import com.fairyland.academic.domain.StudentGuardian;
import com.fairyland.academic.domain.StudentRecord;
import com.fairyland.academic.dto.RegistrationDtos.RegistrationOptions;
import com.fairyland.academic.dto.RegistrationDtos.RegistrationRequest;
import com.fairyland.academic.dto.RegistrationDtos.RegistrationView;
import com.fairyland.academic.dto.RegistrationDtos.StudentUpdateRequest;
import com.fairyland.academic.dto.RegistrationDtos.TeacherOption;
import com.fairyland.academic.repo.CourseRepository;
import com.fairyland.academic.repo.StudentEnrollmentRepository;
import com.fairyland.academic.repo.StudentFeeAccountRepository;
import com.fairyland.academic.repo.StudentGuardianRepository;
import com.fairyland.academic.repo.StudentRecordRepository;
import com.fairyland.common.Role;
import com.fairyland.common.api.ApiException;
import com.fairyland.common.client.ServiceClients.IdentityClient;
import com.fairyland.common.dto.InternalDtos.ProvisionUserRequest;
import com.fairyland.common.dto.InternalDtos.UserInfo;
import com.fairyland.common.security.AccessGuard;
import com.fairyland.common.security.AuthenticatedUser;
import com.fairyland.common.storage.ObjectStorage;
import jakarta.persistence.EntityManager;
import java.io.InputStream;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Year;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

@Service
public class RegistrationService {
  private static final List<String> INSTITUTES = List.of("FAIRYLAND");
  private static final List<String> CLASSES = List.of(
      "Class 1", "Class 2", "Class 3", "Class 4", "Class 5", "Class 6",
      "Class 7", "Class 8", "Class 9", "Class 10", "Class 11", "Class 12");
  private static final List<String> BOARDS = List.of("CBSE", "ICSE", "State Board", "Other");
  private static final List<String> SESSIONS = List.of("2024-25", "2025-26", "2026-27", "2027-28");
  private static final List<String> SUBJECTS = List.of(
      "Physics", "Chemistry", "Mathematics", "Biology", "English", "Hindi",
      "Social Science", "Computer Science", "Economics", "Accountancy");
  private static final List<String> BATCHES = List.of("Morning", "Evening", "Weekend");
  private static final List<String> GENDERS = List.of("Male", "Female", "Other");
  private static final List<String> PAYMENTS = List.of("PAID", "PARTIAL", "UNPAID", "PENDING");
  private static final List<String> ENROLLMENTS = List.of("ACTIVE", "INACTIVE", "PENDING");
  private static final List<String> ACCOUNTS = List.of("ACTIVE", "INACTIVE", "BLOCKED");
  private static final Set<String> PHOTO_TYPES = Set.of("image/jpeg", "image/png", "image/webp");
  private static final Map<String, List<String>> CITIES = cities();

  private final StudentRecordRepository students;
  private final StudentGuardianRepository guardians;
  private final StudentEnrollmentRepository enrollments;
  private final StudentFeeAccountRepository fees;
  private final CourseRepository courses;
  private final IdentityClient identity;
  private final ObjectStorage storage;
  private final EntityManager entityManager;
  private final AdmissionSmsSender admissionSms;

  @Autowired
  public RegistrationService(
      StudentRecordRepository students,
      StudentGuardianRepository guardians,
      StudentEnrollmentRepository enrollments,
      StudentFeeAccountRepository fees,
      CourseRepository courses,
      IdentityClient identity,
      ObjectStorage storage,
      EntityManager entityManager,
      AdmissionSmsSender admissionSms) {
    this.students = students;
    this.guardians = guardians;
    this.enrollments = enrollments;
    this.fees = fees;
    this.courses = courses;
    this.identity = identity;
    this.storage = storage;
    this.entityManager = entityManager;
    this.admissionSms = admissionSms;
  }

  public RegistrationOptions options(AuthenticatedUser user) {
    AccessGuard.requireTeacherOrAdmin(user);
    List<String> courseNames = courseNames();
    List<TeacherOption> teachers = List.of();
    try {
      teachers = identity.byRole(Role.TEACHER).stream().map(item -> new TeacherOption(item.id(), item.fullName())).toList();
    } catch (ApiException ex) {
      teachers = List.of();
    }
    return new RegistrationOptions(
        INSTITUTES, CLASSES, BOARDS, SESSIONS, SUBJECTS, courseNames, BATCHES, teachers,
        List.copyOf(CITIES.keySet()), CITIES, GENDERS, PAYMENTS, ENROLLMENTS, ACCOUNTS, List.of("AMOUNT", "PERCENT"));
  }

  public List<RegistrationView> list(AuthenticatedUser user) {
    if (!user.role().isAdmin() && user.role() != Role.TEACHER) {
      throw new ApiException(HttpStatus.FORBIDDEN, "Only a teacher or administrator can see students");
    }
    Map<UUID, String> teacherNames = teacherNames();
    return students.findAllByOrderByCreatedAtDesc().stream().map(student -> view(student, teacherNames)).toList();
  }

  @Transactional
  public RegistrationView register(AuthenticatedUser user, RegistrationRequest body, MultipartFile photo) {
    AccessGuard.requireTeacherOrAdmin(user);
    String fullName = required(body.fullName(), 160, "Enter the student full name");
    if (body.dateOfBirth() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the date of birth");
    }
    String phone = phone(body.phone(), true);
    String parentName = required(body.parentName(), 160, "Enter the parent or guardian name");
    String parentPhone = phone(body.parentPhone(), true);
    String institute = oneOf(body.institute(), INSTITUTES, "Choose an institute");
    String className = oneOf(body.className(), CLASSES, "Choose a class");
    String session = oneOf(body.academicSession(), SESSIONS, "Choose an academic session");
    String courseName = required(body.courseName(), 160, "Choose a course");
    if (!courseNames().contains(courseName)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a course");
    }
    if (body.admissionDate() == null) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose the admission date");
    }
    if (body.courseStart() != null && body.courseEnd() != null && body.courseEnd().isBefore(body.courseStart())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Course end date must be on or after the start date");
    }
    String paymentStatus = oneOf(body.paymentStatus(), PAYMENTS, "Choose a payment status");
    String enrollmentStatus = oneOf(body.enrollmentStatus(), ENROLLMENTS, "Choose an enrollment status");
    String accountStatus = oneOf(body.accountStatus(), ACCOUNTS, "Choose an account status");
    if (body.password() == null || !body.password().equals(body.confirmPassword())) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Password and confirm password must match");
    }
    String username = username(body.username(), fullName);
    String providedEmail = optionalEmail(body.email());
    String signInEmail = providedEmail == null ? username + "@fairyland.local" : providedEmail;
    String parentEmail = optionalEmail(body.parentEmail());
    String gender = optional(body.gender(), GENDERS);
    String board = optional(body.board(), BOARDS);
    String batch = optional(body.batchName(), BATCHES);
    String state = optionalText(body.state(), 80);
    String city = optionalText(body.city(), 80);
    if (state != null && !CITIES.containsKey(state)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a state");
    }
    String pin = optionalText(body.pinCode(), 10);
    if (pin != null && !pin.matches("\\d{6}")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a 6 digit PIN code");
    }
    List<String> subjects = subjects(body.subjects());
    FeeNumbers money = fees(body, paymentStatus);
    if (photo != null && !photo.isEmpty()) {
      String type = photo.getContentType() == null ? "" : photo.getContentType().toLowerCase(Locale.ROOT);
      if (!PHOTO_TYPES.contains(type) || photo.getSize() > 2_000_000) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Use a JPEG, PNG, or WebP photo under 2 MB");
      }
    }
    UserInfo account;
    try {
      account = identity.provision(new ProvisionUserRequest(fullName, signInEmail, phone, body.password(), "ACTIVE".equals(accountStatus)));
    } catch (ApiException ex) {
      if (ex.getStatus() == HttpStatus.CONFLICT) {
        throw new ApiException(HttpStatus.CONFLICT, "An account with that email already exists");
      }
      throw ex;
    }
    StudentRecord student = new StudentRecord();
    student.setStudentCode(nextCode());
    student.setUserId(account.id());
    student.setUsername(username);
    student.setFullName(fullName);
    student.setDateOfBirth(body.dateOfBirth());
    student.setGender(gender);
    student.setEmail(providedEmail);
    student.setPhone(phone);
    student.setAlternatePhone(phone(body.alternatePhone(), false));
    student.setAddress(optionalText(body.address(), 1000));
    student.setStateName(state);
    student.setCity(city);
    student.setPinCode(pin);
    student.setMapLocationLink(mapLocationLink(body, state, city, pin));
    student.setLatitude(body.latitude());
    student.setLongitude(body.longitude());
    student.setAccountStatus(accountStatus);
    students.save(student);
    identity.assignPublicId(account.id(), student.getStudentCode());
    if (photo != null && !photo.isEmpty()) {
      String key = "students/" + student.getId() + "/photo";
      try {
        storage.put(key, photo.getInputStream(), photo.getSize(), photo.getContentType());
      } catch (java.io.IOException ex) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Could not read the photo");
      }
      student.setPhotoKey(key);
      student.setPhotoContentType(photo.getContentType());
      students.save(student);
    }
    StudentGuardian guardian = new StudentGuardian();
    guardian.setStudentId(student.getId());
    guardian.setFullName(parentName);
    guardian.setPhone(parentPhone);
    guardian.setEmail(parentEmail);
    guardians.save(guardian);
    StudentEnrollment enrollment = new StudentEnrollment();
    enrollment.setStudentId(student.getId());
    enrollment.setInstitute(institute);
    enrollment.setClassName(className);
    enrollment.setBoard(board);
    enrollment.setSchoolName(optionalText(body.schoolName(), 160));
    enrollment.setAcademicSession(session);
    enrollment.setSubjects(subjects.isEmpty() ? null : String.join(", ", subjects));
    enrollment.setPreviousQualification(optionalText(body.previousQualification(), 160));
    enrollment.setCourseName(courseName);
    enrollment.setBatchName(batch);
    enrollment.setTeacherId(body.teacherId());
    enrollment.setAdmissionDate(body.admissionDate());
    enrollment.setCourseStart(body.courseStart());
    enrollment.setCourseEnd(body.courseEnd());
    enrollment.setEnrollmentStatus(enrollmentStatus);
    enrollments.save(enrollment);
    StudentFeeAccount fee = new StudentFeeAccount();
    fee.setStudentId(student.getId());
    fee.setTotalFee(money.total());
    fee.setDiscountType(money.discountType());
    fee.setDiscountValue(money.discountValue());
    fee.setNetFee(money.net());
    fee.setAmountReceived(money.received());
    fee.setOutstanding(money.outstanding());
    fee.setPaymentStatus(paymentStatus);
    fees.save(fee);
    admissionSms.send(student.getId(), fullName, phone, className);
    return view(student, teacherNames());
  }

  @Transactional
  public RegistrationView update(AuthenticatedUser user, UUID id, StudentUpdateRequest body) {
    AccessGuard.requireAdmin(user);
    StudentRecord student = students.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    String fullName = required(body.fullName(), 160, "Enter the student full name");
    String phone = phone(body.phone(), true);
    String className = oneOf(body.className(), CLASSES, "Choose a class");
    String board = optional(body.board(), BOARDS);
    String parentName = required(body.parentName(), 160, "Enter the parent or guardian name");
    String parentPhone = phone(body.parentPhone(), true);
    String session = oneOf(body.academicSession(), SESSIONS, "Choose an academic session");
    String enrollmentStatus = oneOf(body.enrollmentStatus(), ENROLLMENTS, "Choose an enrollment status");
    String accountStatus = oneOf(body.accountStatus(), ACCOUNTS, "Choose an account status");
    student.setFullName(fullName);
    student.setPhone(phone);
    student.setAccountStatus(accountStatus);
    students.save(student);
    StudentGuardian guardian = guardians.findByStudentId(student.getId()).orElseGet(StudentGuardian::new);
    guardian.setStudentId(student.getId());
    guardian.setFullName(parentName);
    guardian.setPhone(parentPhone);
    guardians.save(guardian);
    StudentEnrollment enrollment = enrollments.findByStudentId(student.getId()).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    enrollment.setClassName(className);
    enrollment.setBoard(board);
    enrollment.setAcademicSession(session);
    enrollment.setEnrollmentStatus(enrollmentStatus);
    enrollments.save(enrollment);
    identity.updateAccount(student.getUserId(), fullName, phone, "ACTIVE".equals(accountStatus));
    return view(student, teacherNames());
  }

  @Transactional
  public void delete(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    StudentRecord student = students.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    UUID studentId = student.getId();
    UUID userId = student.getUserId();
    entityManager.createQuery("delete from AdmissionSms message where message.studentId = :id").setParameter("id", studentId).executeUpdate();
    entityManager.createQuery("delete from StudentFeeAccount fee where fee.studentId = :id").setParameter("id", studentId).executeUpdate();
    entityManager.createQuery("delete from StudentEnrollment enrollment where enrollment.studentId = :id").setParameter("id", studentId).executeUpdate();
    entityManager.createQuery("delete from StudentGuardian guardian where guardian.studentId = :id").setParameter("id", studentId).executeUpdate();
    entityManager.createQuery("delete from StudentClassRecord item where item.studentId = :id").setParameter("id", userId).executeUpdate();
    entityManager.createQuery("delete from StudentFee item where item.studentId = :id").setParameter("id", userId).executeUpdate();
    students.delete(student);
    identity.updateAccount(userId, student.getFullName(), student.getPhone(), false);
  }

  public Photo photo(AuthenticatedUser user, UUID id) {
    AccessGuard.requireAdmin(user);
    StudentRecord student = students.findById(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Student not found"));
    if (student.getPhotoKey() == null) {
      throw new ApiException(HttpStatus.NOT_FOUND, "This student has no photo");
    }
    return new Photo(student.getPhotoContentType(), storage.get(student.getPhotoKey()));
  }

  private RegistrationView view(StudentRecord student, Map<UUID, String> teacherNames) {
    StudentGuardian guardian = guardians.findByStudentId(student.getId()).orElse(null);
    StudentEnrollment enrollment = enrollments.findByStudentId(student.getId()).orElse(null);
    StudentFeeAccount fee = fees.findByStudentId(student.getId()).orElse(null);
    List<String> subjects = enrollment == null || enrollment.getSubjects() == null || enrollment.getSubjects().isBlank()
        ? List.of()
        : List.of(enrollment.getSubjects().split(", "));
    UUID teacherId = enrollment == null ? null : enrollment.getTeacherId();
    AdmissionSms sms = admissionSms.latest(student.getId());
    return new RegistrationView(
        student.getId(),
        student.getUserId(),
        student.getStudentCode(),
        student.getUsername(),
        student.getEmail() != null ? student.getEmail() : student.getUsername() + "@fairyland.local",
        student.getFullName(),
        student.getDateOfBirth(),
        student.getGender(),
        student.getEmail(),
        student.getPhone(),
        student.getAlternatePhone(),
        guardian == null ? null : guardian.getFullName(),
        guardian == null ? null : guardian.getPhone(),
        guardian == null ? null : guardian.getEmail(),
        student.getAddress(),
        student.getStateName(),
        student.getCity(),
        student.getPinCode(),
        student.getMapLocationLink(),
        student.getLatitude(),
        student.getLongitude(),
        student.getPhotoKey() != null,
        enrollment == null ? null : enrollment.getInstitute(),
        enrollment == null ? null : enrollment.getClassName(),
        enrollment == null ? null : enrollment.getBoard(),
        enrollment == null ? null : enrollment.getSchoolName(),
        enrollment == null ? null : enrollment.getAcademicSession(),
        subjects,
        enrollment == null ? null : enrollment.getPreviousQualification(),
        enrollment == null ? null : enrollment.getCourseName(),
        enrollment == null ? null : enrollment.getBatchName(),
        teacherId,
        teacherId == null ? null : teacherNames.get(teacherId),
        enrollment == null ? null : enrollment.getAdmissionDate(),
        enrollment == null ? null : enrollment.getCourseStart(),
        enrollment == null ? null : enrollment.getCourseEnd(),
        fee == null ? null : fee.getTotalFee(),
        fee == null ? null : fee.getDiscountType(),
        fee == null ? null : fee.getDiscountValue(),
        fee == null ? null : fee.getNetFee(),
        fee == null ? null : fee.getAmountReceived(),
        fee == null ? null : fee.getOutstanding(),
        fee == null ? null : fee.getPaymentStatus(),
        enrollment == null ? null : enrollment.getEnrollmentStatus(),
        student.getAccountStatus(),
        sms == null ? null : sms.getFromNumber(),
        sms == null ? null : sms.getToNumber(),
        sms == null ? null : sms.getBody(),
        sms == null ? null : sms.getStatus());
  }

  private Map<UUID, String> teacherNames() {
    Map<UUID, String> names = new LinkedHashMap<>();
    try {
      for (UserInfo teacher : identity.byRole(Role.TEACHER)) {
        names.put(teacher.id(), teacher.fullName());
      }
    } catch (ApiException ex) {
      return names;
    }
    return names;
  }

  private String nextCode() {
    return com.fairyland.common.ids.PublicIdGenerator.next(entityManager, "student_code_seq", "STU-");
  }

  private String username(String requested, String fullName) {
    String raw = requested == null || requested.isBlank() ? slug(fullName) : requested.trim().toLowerCase(Locale.ROOT);
    if (!raw.matches("[a-z0-9.]{3,40}")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use a username of 3 to 40 letters, numbers, or dots");
    }
    if (students.existsByUsername(raw)) {
      throw new ApiException(HttpStatus.CONFLICT, "That username is already used");
    }
    return raw;
  }

  private String slug(String name) {
    String cleaned = name.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]+", ".").replaceAll("^\\.|\\.$", "");
    if (cleaned.length() < 3) {
      cleaned = "student";
    }
    String candidate = cleaned.length() > 36 ? cleaned.substring(0, 36) : cleaned;
    int suffix = 1;
    while (students.existsByUsername(candidate)) {
      candidate = cleaned + suffix;
      suffix++;
    }
    return candidate;
  }

  private List<String> courseNames() {
    List<String> names = new ArrayList<>();
    for (Course course : courses.findAllByOrderByCreatedAtDesc()) {
      if (course.getTitle() != null && !course.getTitle().isBlank() && !names.contains(course.getTitle())) {
        names.add(course.getTitle());
      }
    }
    if (names.isEmpty()) {
      names.add("Classroom coaching");
    }
    return names;
  }

  private String optionalEmail(String value) {
    String cleaned = optionalText(value, 160);
    if (cleaned == null) {
      return null;
    }
    if (!cleaned.matches("[^@\\s]+@[^@\\s]+\\.[^@\\s]+")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a valid email");
    }
    return cleaned.toLowerCase(Locale.ROOT);
  }

  private String phone(String value, boolean required) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty()) {
      if (required) {
        throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a phone number");
      }
      return null;
    }
    if (!cleaned.matches("[0-9+ ]{8,20}")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a phone number");
    }
    return cleaned;
  }

  private List<String> subjects(List<String> values) {
    if (values == null || values.isEmpty()) {
      return List.of();
    }
    List<String> chosen = new ArrayList<>();
    for (String value : values) {
      if (value != null && SUBJECTS.contains(value) && !chosen.contains(value)) {
        chosen.add(value);
      }
    }
    return chosen;
  }

  private FeeNumbers fees(RegistrationRequest body, String paymentStatus) {
    BigDecimal total = body.totalFee() == null ? BigDecimal.ZERO : body.totalFee();
    if (total.signum() < 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a fee of zero or more");
    }
    String discountType = body.discountType() == null || body.discountType().isBlank() ? "AMOUNT" : body.discountType().trim().toUpperCase(Locale.ROOT);
    if (!discountType.equals("AMOUNT") && !discountType.equals("PERCENT")) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose an amount or percentage discount");
    }
    BigDecimal discountValue = body.discountValue() == null ? BigDecimal.ZERO : body.discountValue();
    if (discountValue.signum() < 0 || (discountType.equals("PERCENT") && discountValue.compareTo(new BigDecimal("100")) > 0)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Enter a discount from 0 to 100 percent, or an amount within the fee");
    }
    BigDecimal discountAmount = discountType.equals("PERCENT")
        ? total.multiply(discountValue).divide(new BigDecimal("100"), 2, RoundingMode.HALF_UP)
        : discountValue;
    if (discountAmount.compareTo(total) > 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Discount cannot be more than the fee");
    }
    BigDecimal net = total.subtract(discountAmount).setScale(2, RoundingMode.HALF_UP);
    BigDecimal received = body.amountReceived() == null ? BigDecimal.ZERO : body.amountReceived();
    if ("PAID".equals(paymentStatus)) {
      received = net;
    }
    if (received.signum() < 0 || received.compareTo(net) > 0) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Amount received cannot be more than the fee after discount");
    }
    return new FeeNumbers(total.setScale(2, RoundingMode.HALF_UP), discountType, discountValue.setScale(2, RoundingMode.HALF_UP), net, received.setScale(2, RoundingMode.HALF_UP), net.subtract(received));
  }

  private String required(String value, int max, String message) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty() || cleaned.length() > max) {
      throw new ApiException(HttpStatus.BAD_REQUEST, message);
    }
    return cleaned;
  }

  private String mapLocationLink(RegistrationRequest body, String state, String city, String pin) {
    String provided = optionalText(body.mapLocationLink(), 1000);
    if (provided != null) {
      return provided;
    }
    if (body.latitude() != null && body.longitude() != null) {
      return "https://www.google.com/maps/search/?api=1&query="
          + body.latitude() + "," + body.longitude();
    }
    StringBuilder query = new StringBuilder();
    if (body.address() != null && !body.address().isBlank()) {
      query.append(body.address().trim());
    }
    if (city != null && !city.isBlank()) {
      if (!query.isEmpty()) {
        query.append(", ");
      }
      query.append(city.trim());
    }
    if (state != null && !state.isBlank()) {
      if (!query.isEmpty()) {
        query.append(", ");
      }
      query.append(state.trim());
    }
    if (pin != null && !pin.isBlank()) {
      if (!query.isEmpty()) {
        query.append(" ");
      }
      query.append(pin.trim());
    }
    if (query.isEmpty()) {
      return null;
    }
    return "https://www.google.com/maps/search/?api=1&query="
        + URLEncoder.encode(query.toString(), StandardCharsets.UTF_8);
  }

  private String optionalText(String value, int max) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty()) {
      return null;
    }
    if (cleaned.length() > max) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Use " + max + " characters or fewer");
    }
    return cleaned;
  }

  private String oneOf(String value, List<String> allowed, String message) {
    String cleaned = value == null ? "" : value.trim();
    if (!allowed.contains(cleaned)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, message);
    }
    return cleaned;
  }

  private String optional(String value, List<String> allowed) {
    String cleaned = value == null ? "" : value.trim();
    if (cleaned.isEmpty()) {
      return null;
    }
    if (!allowed.contains(cleaned)) {
      throw new ApiException(HttpStatus.BAD_REQUEST, "Choose a listed value");
    }
    return cleaned;
  }

  private static Map<String, List<String>> cities() {
    Map<String, List<String>> rows = new LinkedHashMap<>();
    rows.put("Andhra Pradesh", List.of("Visakhapatnam", "Vijayawada", "Guntur"));
    rows.put("Arunachal Pradesh", List.of("Itanagar", "Naharlagun"));
    rows.put("Assam", List.of("Guwahati", "Silchar", "Dibrugarh"));
    rows.put("Bihar", List.of("Patna", "Gaya", "Muzaffarpur"));
    rows.put("Chhattisgarh", List.of("Raipur", "Bhilai", "Bilaspur"));
    rows.put("Delhi", List.of("New Delhi", "Dwarka", "Rohini"));
    rows.put("Goa", List.of("Panaji", "Margao", "Vasco da Gama"));
    rows.put("Gujarat", List.of("Ahmedabad", "Surat", "Vadodara", "Rajkot"));
    rows.put("Haryana", List.of("Gurugram", "Faridabad", "Panipat"));
    rows.put("Himachal Pradesh", List.of("Shimla", "Dharamshala", "Solan"));
    rows.put("Jharkhand", List.of("Ranchi", "Jamshedpur", "Dhanbad"));
    rows.put("Karnataka", List.of("Bengaluru", "Mysuru", "Mangaluru", "Hubballi"));
    rows.put("Kerala", List.of("Thiruvananthapuram", "Kochi", "Kozhikode"));
    rows.put("Madhya Pradesh", List.of("Bhopal", "Indore", "Jabalpur", "Gwalior"));
    rows.put("Maharashtra", List.of("Mumbai", "Pune", "Nagpur", "Nashik"));
    rows.put("Manipur", List.of("Imphal"));
    rows.put("Meghalaya", List.of("Shillong"));
    rows.put("Mizoram", List.of("Aizawl"));
    rows.put("Nagaland", List.of("Kohima", "Dimapur"));
    rows.put("Odisha", List.of("Bhubaneswar", "Cuttack", "Rourkela"));
    rows.put("Punjab", List.of("Ludhiana", "Amritsar", "Jalandhar"));
    rows.put("Rajasthan", List.of("Jaipur", "Jodhpur", "Udaipur", "Kota"));
    rows.put("Sikkim", List.of("Gangtok"));
    rows.put("Tamil Nadu", List.of("Chennai", "Coimbatore", "Madurai"));
    rows.put("Telangana", List.of("Hyderabad", "Warangal", "Nizamabad"));
    rows.put("Tripura", List.of("Agartala"));
    rows.put("Uttar Pradesh", List.of("Lucknow", "Noida", "Kanpur", "Varanasi"));
    rows.put("Uttarakhand", List.of("Dehradun", "Haridwar", "Haldwani"));
    rows.put("West Bengal", List.of("Kolkata", "Howrah", "Siliguri"));
    return rows;
  }

  public record Photo(String contentType, InputStream stream) {}

  private record FeeNumbers(BigDecimal total, String discountType, BigDecimal discountValue, BigDecimal net, BigDecimal received, BigDecimal outstanding) {}
}
