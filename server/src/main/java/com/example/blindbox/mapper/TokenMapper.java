package com.example.blindbox.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.example.blindbox.entity.Token;
import org.apache.ibatis.annotations.Mapper;

@Mapper
public interface TokenMapper extends BaseMapper<Token> {
}
