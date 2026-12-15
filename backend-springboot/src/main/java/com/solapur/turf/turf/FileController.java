package com.solapur.turf.turf;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.auth.UserRole;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.Resource;
import org.springframework.core.io.UrlResource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.io.IOException;
import java.nio.file.Path;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;

@RestController
@RequestMapping("/api/files")
@RequiredArgsConstructor
public class FileController {

    private static final Set<String> ALLOWED_TYPES = Set.of("turfs", "documents", "avatars");
    private static final Pattern SAFE_FILENAME = Pattern.compile(
            "^[a-f0-9\\-]{36}\\.(jpg|jpeg|png|webp|pdf)$", Pattern.CASE_INSENSITIVE);
    private static final Pattern SAFE_ID = Pattern.compile(
            "^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$",
            Pattern.CASE_INSENSITIVE);

    private final FileStorageService fileStorageService;
    private final TurfOwnerRepository turfOwnerRepository;

    @GetMapping("/{type}/{id}/{fileName:.+}")
    public ResponseEntity<Resource> getFile(
            @PathVariable String type,
            @PathVariable String id,
            @PathVariable String fileName,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            HttpServletRequest request) {

        if (!ALLOWED_TYPES.contains(type)) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN).build();
        }
        if (!SAFE_ID.matcher(id).matches()) {
            return ResponseEntity.status(HttpStatus.BAD_REQUEST).build();
        }
        if (!SAFE_FILENAME.matcher(fileName).matches()) {
            return ResponseEntity.status(HttpStatus.BAD_REQUEST).build();
        }

        // Sensitive KYC verification documents require ADMIN or owning OWNER
        if ("documents".equals(type)) {
            if (userDetails == null) {
                return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
            }
            boolean isAdmin = userDetails.getUser().getRole() == UserRole.ADMIN;
            if (!isAdmin) {
                UUID ownerId = UUID.fromString(id);
                boolean ownsDocument = turfOwnerRepository.findByUserId(userDetails.getUser().getId())
                        .map(owner -> owner.getId().equals(ownerId))
                        .orElse(false);
                if (!ownsDocument) {
                    return ResponseEntity.status(HttpStatus.FORBIDDEN).build();
                }
            }
        }

        try {
            Path basePath = fileStorageService.getStorageRoot();
            Path filePath = basePath.resolve(type).resolve(id).resolve(fileName)
                    .normalize().toAbsolutePath();

            if (!filePath.startsWith(basePath)) {
                return ResponseEntity.status(HttpStatus.FORBIDDEN).build();
            }

            Resource resource = new UrlResource(filePath.toUri());
            if (!resource.exists() || !resource.isReadable()) {
                return ResponseEntity.notFound().build();
            }

            String contentType = request.getServletContext()
                    .getMimeType(resource.getFile().getAbsolutePath());
            if (contentType == null) {
                contentType = "application/octet-stream";
            }

            String disposition = contentType.startsWith("image/")
                    ? "inline; filename=\"" + fileName + "\""
                    : "attachment; filename=\"" + fileName + "\"";

            return ResponseEntity.ok()
                    .contentType(MediaType.parseMediaType(contentType))
                    .header(HttpHeaders.CONTENT_DISPOSITION, disposition)
                    .header("X-Content-Type-Options", "nosniff")
                    .body(resource);

        } catch (IOException ex) {
            return ResponseEntity.internalServerError().build();
        }
    }
}
