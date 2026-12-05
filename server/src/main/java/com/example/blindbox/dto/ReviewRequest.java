package com.example.blindbox.dto;

import lombok.Data;

import java.util.List;

@Data
public class ReviewRequest {
    private Integer rating;
    private String content;
    private List<String> images;
}
