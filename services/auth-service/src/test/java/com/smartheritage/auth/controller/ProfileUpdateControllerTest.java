package com.smartheritage.auth.controller;

import com.smartheritage.auth.entity.User;
import com.smartheritage.auth.repository.UserRepository;
import com.smartheritage.auth.service.RefreshTokenService;
import com.smartheritage.common.security.JwtService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * XDPMHDT-123: PUT /api/auth/me - sửa họ tên, ngôn ngữ ưu tiên của chính mình.
 * Chạy: mvn -pl services/auth-service test
 */
@WebMvcTest(AuthController.class)
class ProfileUpdateControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private UserRepository userRepository;
    @MockitoBean
    private RefreshTokenService refreshTokenService;
    @MockitoBean
    private PasswordEncoder passwordEncoder;
    @MockitoBean
    private JwtService jwtService;

    private static User visitor(boolean locked) {
        return User.builder().id(2L).username("visitor_an").email("visitor_an@example.com")
                .passwordHash("$2a$10$hash").fullName("Nguyễn An").preferredLanguage("vi")
                .role("VISITOR").locked(locked).build();
    }

    private org.springframework.test.web.servlet.ResultActions putMe(String json) throws Exception {
        return mockMvc.perform(put("/api/auth/me")
                .header("X-User-Id", "2").header("X-User-Role", "VISITOR")
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    @Test
    void khongDangNhap_401() throws Exception {
        mockMvc.perform(put("/api/auth/me").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"preferredLanguage\":\"en\"}"))
                .andExpect(status().isUnauthorized());
        verifyNoInteractions(userRepository);
    }

    @Test
    void khongGuiTruongNao_400() throws Exception {
        putMe("{}").andExpect(status().isBadRequest());
        verify(userRepository, never()).save(any());
    }

    @Test
    void doiNgonNgu_luuVaTraHoSoMoi_chuanHoaChuThuong() throws Exception {
        User u = visitor(false);
        when(userRepository.findById(2L)).thenReturn(Optional.of(u));
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));

        putMe("{\"preferredLanguage\":\" EN \"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.userId").value(2))
                .andExpect(jsonPath("$.preferredLanguage").value("en"))
                .andExpect(jsonPath("$.fullName").value("Nguyễn An"))
                .andExpect(jsonPath("$.passwordHash").doesNotExist());
        verify(userRepository).findById(2L);
        verify(userRepository).save(u);
    }

    @Test
    void doiHoTen_giuNguyenNgonNgu_vaCatKhoangTrang() throws Exception {
        User u = visitor(false);
        when(userRepository.findById(2L)).thenReturn(Optional.of(u));
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));

        putMe("{\"fullName\":\"  Trần Bình  \"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.fullName").value("Trần Bình"))
                .andExpect(jsonPath("$.preferredLanguage").value("vi"));
    }

    @Test
    void ngonNguSaiDinhDang_400() throws Exception {
        for (String bad : new String[]{"tiếng việt", "english-long-x", "e", "en_US", ""}) {
            putMe("{\"preferredLanguage\":\"" + bad + "\"}").andExpect(status().isBadRequest());
        }
        verify(userRepository, never()).save(any());
    }

    @Test
    void hoTenQua100KyTu_400() throws Exception {
        putMe("{\"fullName\":\"" + "a".repeat(101) + "\"}").andExpect(status().isBadRequest());
        verify(userRepository, never()).save(any());
    }

    @Test
    void taiKhoanBiKhoa_403() throws Exception {
        when(userRepository.findById(2L)).thenReturn(Optional.of(visitor(true)));
        putMe("{\"preferredLanguage\":\"en\"}").andExpect(status().isForbidden());
        verify(userRepository, never()).save(any());
    }

    @Test
    void taiKhoanDaXoa_404() throws Exception {
        when(userRepository.findById(2L)).thenReturn(Optional.empty());
        putMe("{\"fullName\":\"An\"}").andExpect(status().isNotFound());
    }
}
