plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

import java.util.Properties
import java.io.FileInputStream

// Função para gerar versionCode único baseado em timestamp
fun generateVersionCode(): Int {
    // Base version code from pubspec.yaml (último número antes do +)
    val baseVersionCode = flutter.versionCode
    
    // Timestamp em segundos (desde 2024-01-01 para manter números menores)
    val baseTimestamp = 1704067200L // 2024-01-01 00:00:00 UTC
    val currentTimestamp = System.currentTimeMillis() / 1000
    val timestampOffset = (currentTimestamp - baseTimestamp).toInt()
    
    // Combinar base version com timestamp para garantir unicidade
    // Formato: baseVersion * 10000000 + timestampOffset
    // Isso permite até 10 milhões de builds por versão base
    val uniqueVersionCode = baseVersionCode * 10_000_000 + timestampOffset
    
    println("🔢 Generated versionCode: $uniqueVersionCode (base: $baseVersionCode, timestamp offset: $timestampOffset)")
    
    return uniqueVersionCode
}

// Configuração para keystores
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.ibyt.connect_acd"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    // Configurações específicas para evitar problemas
    buildFeatures {
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    tasks.withType<JavaCompile> {
        options.compilerArgs.add("-Xlint:-options")
    }

    // Configuração de signing
    signingConfigs {
        // Tentar obter propriedades do arquivo key.properties ou variáveis de ambiente
        val keyAlias = keystoreProperties["keyAlias"] as String? ?: System.getenv("KEY_ALIAS")
        val keyPassword = keystoreProperties["keyPassword"] as String? ?: System.getenv("KEY_PASSWORD")
        val storePassword = keystoreProperties["storePassword"] as String? ?: System.getenv("STORE_PASSWORD")
        val storeFilePath = keystoreProperties["storeFile"] as String? ?: System.getenv("KEYSTORE_FILE")
        
        // Só criar signingConfig release se todos os parâmetros estiverem disponíveis
        if (keyAlias != null && keyPassword != null && storePassword != null && storeFilePath != null) {
            create("release") {
                this.keyAlias = keyAlias
                this.keyPassword = keyPassword
                this.storePassword = storePassword
                this.storeFile = file(storeFilePath)
            }
            println("✅ Release signing config criado com keystore: $storeFilePath")
        } else {
            println("⚠️ Release signing não configurado - release build usará debug signing")
            println("⚠️ Parâmetros faltando: keyAlias=${keyAlias != null}, keyPassword=${keyPassword != null}, storePassword=${storePassword != null}, storeFile=${storeFilePath != null}")
        }
    }

    defaultConfig {
        applicationId = "com.ibyt.connect_acd"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = generateVersionCode()
        versionName = flutter.versionName
        
        // Configurações adicionais para evitar problemas
        multiDexEnabled = true
        
        // Garantir suporte a densidade de tela e arquiteturas
        ndk {
            abiFilters.addAll(listOf("armeabi-v7a", "arm64-v8a", "x86_64"))
        }
        
        // Configurações específicas para App Bundle no Google Play
        manifestPlaceholders["appName"] = "@string/app_name"
    }

    buildTypes {
        release {
            // Verificar se há configuração de keystore válida
            val hasKeystore = keystoreProperties["keyAlias"] != null || System.getenv("KEY_ALIAS") != null
            
            if (hasKeystore) {
                println("✅ Production keystore configured, using RELEASE SIGNING")
                try {
                    signingConfig = signingConfigs.getByName("release")
                } catch (e: Exception) {
                    println("⚠️  Erro ao obter signingConfig release: ${e.message}, usando debug")
                    signingConfig = signingConfigs.getByName("debug")
                }
            } else {
                println("⚠️  Production keystore NOT configured, using DEBUG SIGNING")
                println("⚠️  This build will be REJECTED by Google Play Store!")
                signingConfig = signingConfigs.getByName("debug")
            }
            
            // Habilitar R8/ProGuard para otimização
            isMinifyEnabled = true
            isShrinkResources = true
            isDebuggable = false
            
            // Configurações específicas para App Bundle e mapping files
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            
            // Preservar arquivos de mapping para desofuscação no Google Play Console
            postprocessing {
                isOptimizeCode = true
                isObfuscate = true
                isRemoveUnusedCode = true
                isRemoveUnusedResources = true
                proguardFiles("proguard-rules.pro")
            }
        }
        debug {
            signingConfig = signingConfigs.getByName("debug")
            isDebuggable = true
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
    
    // Configurações do Bundle para Google Play
    bundle {
        language {
            enableSplit = false  // Não dividir por idioma para evitar problemas
        }
        density {
            enableSplit = true   // Dividir por densidade de tela
        }
        abi {
            enableSplit = true   // Dividir por arquitetura
        }
        
        // Configurações específicas para resolver problemas do Google Play
        texture {
            enableSplit = false  // Não dividir por textura
        }
    }
    
    // Configurações adicionais para App Bundle
    androidResources {
        // generateLocaleConfig = true  // Removido para evitar conflito com resources.properties
    }
}

flutter {
    source = "../.."
}
