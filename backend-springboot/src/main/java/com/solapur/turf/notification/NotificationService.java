package com.solapur.turf.notification;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.Notification;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.ValidationUtil;
import com.solapur.turf.user.User;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import jakarta.annotation.PostConstruct;
import java.nio.file.Paths;
import java.util.List;
import java.util.UUID;

@Slf4j
@Service
public class NotificationService {

    private final JavaMailSender mailSender;
    private final NotificationRepository notificationRepository;

    public NotificationService(JavaMailSender mailSender) {
        this(mailSender, null);
    }

    @Autowired
    public NotificationService(JavaMailSender mailSender, NotificationRepository notificationRepository) {
        this.mailSender = mailSender;
        this.notificationRepository = notificationRepository;
    }

    @Value("${firebase.config.path:}")
    private String firebaseConfigPath;

    @Value("${firebase.config.json:}")
    private String firebaseConfigJson;

    @PostConstruct
    public void initialize() {
        try {
            GoogleCredentials credentials = null;

            // 1. Try to load from provided JSON string (Environment Variable)
            if (firebaseConfigJson != null && !firebaseConfigJson.isBlank()) {
                credentials = GoogleCredentials.fromStream(
                        new java.io.ByteArrayInputStream(firebaseConfigJson.getBytes()));
                log.info("Loading Firebase credentials from provided JSON string.");
            }
            // 2. Try to load from Classpath file
            else if (firebaseConfigPath != null && !firebaseConfigPath.isBlank()) {
                org.springframework.core.io.Resource resource = new org.springframework.core.io.ClassPathResource(firebaseConfigPath);
                String safeName = Paths.get(firebaseConfigPath).getFileName().toString();
                if (resource.exists()) {
                    credentials = GoogleCredentials.fromStream(resource.getInputStream());
                    log.info("Loading Firebase credentials from classpath resource: {}", safeName);
                } else {
                    log.warn("Firebase config resource not found ({}). Skipping initialization.", safeName);
                    return;
                }
            } else {
                log.warn("No Firebase configuration provided. Push notifications will be disabled.");
                return;
            }

            if (credentials != null) {
                FirebaseOptions options = FirebaseOptions.builder()
                        .setCredentials(credentials)
                        .build();

                if (FirebaseApp.getApps().isEmpty()) {
                    FirebaseApp.initializeApp(options);
                    log.info("Firebase application has been initialized successfully.");
                }
            }
        } catch (Exception e) {
            log.error("Failed to initialize Firebase: {}", e.getMessage());
        }
    }

    @Transactional
    public void persistNotification(User user, String title, String message, String type) {
        if (notificationRepository == null || user == null) {
            return;
        }
        String safeTitle = title != null && title.length() > 255 ? title.substring(0, 255) : title;
        String safeMsg = message != null && message.length() > 1000 ? message.substring(0, 1000) : message;
        notificationRepository.save(com.solapur.turf.notification.Notification.builder()
                .user(user)
                .title(safeTitle != null ? safeTitle : "Notification")
                .message(safeMsg != null ? safeMsg : "")
                .notificationType(type)
                .isRead(false)
                .build());
    }

    @Transactional(readOnly = true)
    public List<NotificationDto> getMyNotifications(UUID userId) {
        if (notificationRepository == null) {
            return List.of();
        }
        return notificationRepository.findTop50ByUserIdOrderByCreatedAtDesc(userId).stream()
                .map(this::mapToDto)
                .toList();
    }

    @Transactional
    public NotificationDto markAsRead(UUID userId, UUID notificationId) {
        if (notificationRepository == null) {
            throw new ApiException("Notification store unavailable", HttpStatus.SERVICE_UNAVAILABLE);
        }
        com.solapur.turf.notification.Notification entity = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new ApiException("Notification not found", HttpStatus.NOT_FOUND));
        if (!entity.getUser().getId().equals(userId)) {
            throw new ApiException("You cannot modify another user's notification", HttpStatus.FORBIDDEN);
        }
        entity.setRead(true);
        return mapToDto(notificationRepository.save(entity));
    }

    @Transactional
    public int markAllRead(UUID userId) {
        if (notificationRepository == null) {
            return 0;
        }
        return notificationRepository.markAllReadByUserId(userId);
    }

    private NotificationDto mapToDto(com.solapur.turf.notification.Notification n) {
        return NotificationDto.builder()
                .id(n.getId())
                .title(n.getTitle())
                .message(n.getMessage())
                .notificationType(n.getNotificationType())
                .isRead(n.isRead())
                .createdAt(n.getCreatedAt())
                .build();
    }

    @Async
    public void sendPushNotification(String token, String title, String body) {
        if (token == null || token.isEmpty()) {
            log.warn("No FCM token provided for notification: {}", title);
            return;
        }

        try {
            if (FirebaseApp.getApps().isEmpty()) {
                log.warn("Firebase not initialized. Cannot send notification: {}", title);
                return;
            }

            Message message = Message.builder()
                    .setToken(token)
                    .setNotification(Notification.builder()
                            .setTitle(title)
                            .setBody(body)
                            .build())
                    .putData("click_action", "FLUTTER_NOTIFICATION_CLICK")
                    .build();

            String response = FirebaseMessaging.getInstance().send(message);
            log.info("Successfully sent push notification id={}", response);
        } catch (Exception e) {
            log.error("Error sending FCM notification: {}", e.getMessage());
        }
    }

    @Async
    public void sendOtpEmail(String to, String otp) {
        String masked = ValidationUtil.maskEmail(to);
        try {
            SimpleMailMessage message = new SimpleMailMessage();
            message.setTo(to);
            message.setSubject("Solapur Turf - Reset Password OTP");
            message.setText("Your OTP for resetting your password is: " + otp +
                "\n\nThis OTP is valid for 10 minutes. Do not share it with anyone.");

            mailSender.send(message);
            log.info("OTP email sent successfully to {}", masked);
        } catch (Exception e) {
            log.error("Failed to send OTP email to {}: {}", masked, e.getMessage());
        }
    }

    @Async
    public void sendLoginOtpEmail(String to, String otp) {
        String masked = ValidationUtil.maskEmail(to);
        try {
            SimpleMailMessage message = new SimpleMailMessage();
            message.setTo(to);
            message.setSubject("Solapur Turf - Your Sign-In Verification Code");
            message.setText("Your 6-digit Solapur Turf sign-in code is: " + otp +
                "\n\nThis OTP expires in 10 minutes. Never share this code with anyone.");

            mailSender.send(message);
            log.info("Login OTP email sent successfully to {}", masked);
        } catch (Exception e) {
            log.error("Failed to send login OTP email to {}: {}", masked, e.getMessage());
        }
    }
}
