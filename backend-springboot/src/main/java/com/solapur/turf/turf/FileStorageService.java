package com.solapur.turf.turf;

import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.FileUploadValidator;
import jakarta.annotation.PostConstruct;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.UUID;

@Service
public class FileStorageService {

    private final Path storageRoot;
    private final FileUploadValidator fileUploadValidator;

    public FileStorageService(
            @Value("${app.storage.upload-dir:uploads}") String uploadDir,
            FileUploadValidator fileUploadValidator) {
        this.storageRoot = Paths.get(uploadDir).toAbsolutePath().normalize();
        this.fileUploadValidator = fileUploadValidator;
    }

    @PostConstruct
    public void init() {
        try {
            Files.createDirectories(storageRoot);
        } catch (IOException e) {
            throw new IllegalStateException("Could not create storage directory", e);
        }
    }

    public Path getStorageRoot() {
        return storageRoot;
    }

    public String storeFile(MultipartFile file, String subFolder) {
        if (subFolder == null || subFolder.contains("..") || subFolder.contains("\\")) {
            throw new ApiException("Invalid storage folder", HttpStatus.BAD_REQUEST);
        }

        if (subFolder.startsWith("documents")) {
            fileUploadValidator.validateDocumentUpload(file);
        } else {
            fileUploadValidator.validateImageUpload(file);
        }

        try {
            String originalFileName = file.getOriginalFilename();
            String fileExtension = "";
            if (originalFileName != null && originalFileName.lastIndexOf(".") != -1) {
                fileExtension = originalFileName.substring(originalFileName.lastIndexOf(".")).toLowerCase();
                fileExtension = fileExtension.replaceAll("[^a-z0-9.]", "");
            }

            String safeFileName = UUID.randomUUID() + fileExtension;

            Path targetFolder = storageRoot.resolve(subFolder).normalize();
            if (!targetFolder.startsWith(storageRoot)) {
                throw new ApiException("Invalid storage path", HttpStatus.BAD_REQUEST);
            }
            Files.createDirectories(targetFolder);

            Path targetLocation = targetFolder.resolve(safeFileName).normalize();
            if (!targetLocation.startsWith(targetFolder)) {
                throw new ApiException("Invalid file path", HttpStatus.BAD_REQUEST);
            }

            try (InputStream in = file.getInputStream()) {
                Files.copy(in, targetLocation, StandardCopyOption.REPLACE_EXISTING);
            }
            return "/api/files/" + subFolder + "/" + safeFileName;
        } catch (IOException ex) {
            throw new ApiException("Could not store file. Please try again.", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }
}
